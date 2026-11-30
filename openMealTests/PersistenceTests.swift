import XCTest
import SwiftData
import UIKit
import OpenMealCore
@testable import openMeal

@MainActor final class PersistenceTests: XCTestCase {
    func testStockDisplayPreservesExactEstimatedUnknownAndMixedQuantities() {
        let food = IngredientDefinition(id: "om-atta", name: "Whole wheat atta")
        let locale = Locale(identifier: "en_US")
        func text(_ lots: [InventoryLot]) -> String { Format.stockSummary(InventoryStock.summary(for: food, lots: lots), locale: locale) }
        let exact = InventoryLot(ingredientID: food.id, remainingQuantity: 5000, confidence: .exact)
        let estimated = InventoryLot(ingredientID: food.id, remainingQuantity: 5000, confidence: .estimated, status: "active")
        let unknown = InventoryLot(ingredientID: food.id, confidence: .unknown, status: "active")
        XCTAssertEqual(text([exact]), "5,000 g in stock")
        XCTAssertEqual(text([estimated]), "≈5,000 g in stock")
        XCTAssertEqual(text([unknown]), "Quantity unknown")
        XCTAssertEqual(text([]), "No stock")
        XCTAssertEqual(text([.init(ingredientID: food.id, remainingQuantity: 0, confidence: .estimated)]), "No stock")
        XCTAssertEqual(text([.init(ingredientID: food.id, remainingQuantity: 5000, confidence: .exact, status: "inactive")]), "No stock")
        XCTAssertEqual(text([exact, estimated, unknown]), "≈10,000 g in stock · Quantity unknown")
        XCTAssertEqual(text([.init(ingredientID: food.id, remainingQuantity: Decimal(string: "0.0001"), confidence: .exact)]), "0.0001 g in stock")
    }
    func testExistingActiveInventoryLoadsWithoutReimportResetOrPayloadRewrite() throws {
        let container = try AppStore.container(inMemory: true)
        var legacy = StoreState()
        legacy.ingredients = [.init(id: "om-atta", name: "Whole wheat atta", basis: .asSold)]
        legacy.lots = [.init(id: "lot", ingredientID: "om-atta", originalQuantity: 5000, remainingQuantity: 5000, confidence: .estimated, status: "active")]
        legacy.recipes = [.init(id: "recipe", name: "Existing recipe", ingredients: [.init(ingredientID: "om-atta", quantity: 75, basis: .asSold)])]
        legacy.plans = [.init(id: "plan", name: "Existing plan", startDate: "2026-12-01", endDate: "2026-12-01")]
        legacy.meals = [.init(id: "meal", planID: "plan", recipeID: "recipe", name: "Existing meal", date: "2026-12-01", time: "12:00")]
        legacy.settings.displayName = "Existing profile"
        let payload = try CoreJSON.encoder().encode(legacy)
        let context = ModelContext(container); context.autosaveEnabled = false
        let record = Snapshot(payload: payload); context.insert(record); try context.save()
        let store = try AppStore(container: container)
        XCTAssertEqual(store.state, legacy)
        XCTAssertEqual(record.payload, payload); XCTAssertEqual(record.generation, 1)
        XCTAssertEqual(Format.stockSummary(InventoryStock.summary(for: store.state.ingredients[0], lots: store.state.lots), locale: Locale(identifier: "en_US")), "≈5,000 g in stock")
        XCTAssertEqual(try AppStore(container: container).state, legacy)
        let persisted = try XCTUnwrap(try ModelContext(container).fetch(FetchDescriptor<Snapshot>()).first)
        XCTAssertEqual(persisted.payload, payload); XCTAssertEqual(persisted.generation, 1)
    }
    func testCookingCanOmitOptionalIngredientsWithoutInventingUsage() throws {
        let required=RecipeIngredient(id:"required",ingredientID:"chicken",quantity:100)
        let optional=RecipeIngredient(id:"optional",ingredientID:"oil",quantity:5,optional:true)
        let actual=try CookingDraft.actualIngredients(lines:[required,optional],amounts:["required":"120","optional":"0"])
        XCTAssertEqual(actual.map(\.id),["required"]);XCTAssertEqual(actual[0].quantity,120)
        XCTAssertThrowsError(try CookingDraft.actualIngredients(lines:[required],amounts:["required":"0"]))
    }
    func testStrictNumericInput() throws {
        for text in ["12abc", "1,000", "1e3", "NaN", "-1", ".5", ""] { XCTAssertThrowsError(try Format.decimal(text)) }
        XCTAssertEqual(try Format.decimal("12.5"), Decimal(string: "12.5"))
        XCTAssertEqual(try Format.decimal("0", allowZero: true), 0)
    }
    func testDisplayRoundingNeverChangesExactEditValue() throws {
        let value = try XCTUnwrap(Decimal(string: "1.234567", locale: Locale(identifier: "en_US_POSIX")))
        XCTAssertEqual(Format.number(value, locale: Locale(identifier: "en_US_POSIX")), "1.235")
        XCTAssertEqual(Format.input(value), "1.234567")
        XCTAssertEqual(try Format.decimal(Format.input(value)), value)
        XCTAssertEqual(Format.number(nil), "Unknown")
        XCTAssertEqual(Format.input(nil), "")
    }
    func testRollingWeightTrendDoesNotInsertMissingDays() {
        let records = [BodyMeasurement(date: "2026-11-01", kind: "weight", value: 72, unit: "kg"), BodyMeasurement(date: "2026-11-10", kind: "weight", value: 74, unit: "kg")]
        let trend = MeasurementTrend.rolling(records)
        XCTAssertEqual(trend.count, 2); XCTAssertEqual(trend[0].value, 72); XCTAssertEqual(trend[1].value, 73)
    }
    func testCommittedStateSurvivesFreshContextAndRejectedChangeDoesNotPublish() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        try store.transaction { $0.ingredients.append(.init(id: "chicken", name: "Chicken")) }
        let reloaded = try AppStore(container: container)
        XCTAssertEqual(reloaded.state.ingredients.map(\.id), ["chicken"])
        let before = store.state
        XCTAssertThrowsError(try store.transaction { state in state.lots.append(.init(ingredientID: "missing", originalQuantity: 5, remainingQuantity: 5, confidence: .exact)) })
        XCTAssertEqual(store.state, before)
        XCTAssertEqual(try AppStore(container: container).state, before)
    }
    func testPurchasePreparationPartialConsumptionAcrossReload() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        try store.transaction { state in
            state.ingredients.append(.init(id: "food", name: "Food", nutrition: .init(calories: 100, protein: 20, carbohydrates: 0, fat: 2), source: "Synthetic test fixture"))
            try InventoryEngine.purchase(state: &state, lot: .init(id: "lot", ingredientID: "food", originalQuantity: 1000, remainingQuantity: 1000, confidence: .exact), operationID: "purchase")
            let line = RecipeIngredient(ingredientID: "food", quantity: 200)
            let estimate = try NutritionEngine.estimate([line], ingredients: state.ingredients)
            try InventoryEngine.prepare(state: &state, batch: .init(id: "batch", name: "Food", actualIngredients: [line], originalPortions: 2, remainingPortions: 2, nutrition: estimate), operationID: "prepare")
        }
        let reloaded = try AppStore(container: container)
        try reloaded.transaction { try InventoryEngine.consume(state: &$0, batchID: "batch", portions: 1, mealID: nil, operationID: "eat") }
        try reloaded.transaction { try InventoryEngine.consume(state: &$0, batchID: "batch", portions: 1, mealID: nil, operationID: "eat") }
        XCTAssertEqual(reloaded.state.lots.first?.remainingQuantity, 800)
        XCTAssertEqual(reloaded.state.consumptions.count, 1)
        XCTAssertEqual(try AppStore(container: container).state.batches.first?.remainingPortions, 1)
    }
    func testDiskContainerReopens() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".store")
        defer { for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) } }
        func container() throws -> ModelContainer { try ModelContainer(for: Snapshot.self, configurations: ModelConfiguration(url: url)) }
        do { let store = try AppStore(container: container()); try store.transaction { $0.settings.displayName = "Persistence check" } }
        let reopened = try AppStore(container: container())
        XCTAssertEqual(reopened.state.settings.displayName, "Persistence check")
    }
    func testPhotoPackageRoundTripAndUnsafeNamesRejected() throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in UIColor.green.setFill(); context.fill(CGRect(x: 0, y: 0, width: 8, height: 8)) }
        let asset = try LocalImages.store(XCTUnwrap(image.jpegData(compressionQuality: 0.8)))
        defer { if let url = try? LocalImages.url(asset) { try? FileManager.default.removeItem(at: url) } }
        var state = StoreState(); state.images = [asset]; state.ingredients = [.init(name: "Photo ingredient", imageID: asset.id)]
        let package = try PhotoBackup.create(state: state)
        let validated = try PhotoBackup.validate(package)
        XCTAssertEqual(validated.state, state); XCTAssertEqual(validated.photos.count, 1)
        let bad = FileWrapper(directoryWithFileWrappers: ["../escape.jpg": FileWrapper(regularFileWithContents: Data([0]))])
        XCTAssertThrowsError(try PhotoBackup.validate(bad))
        XCTAssertFalse(LocalImages.safeName("../escape.jpg"))
        XCTAssertThrowsError(try LocalImages.validated(Data([0, 1, 2])))
    }
    func testCorruptPayloadIsNeverReset() throws {
        let container = try AppStore.container(inMemory: true)
        let context = ModelContext(container); context.insert(Snapshot(payload: Data("broken".utf8))); try context.save()
        XCTAssertThrowsError(try AppStore(container: container))
        XCTAssertEqual(try context.fetch(FetchDescriptor<Snapshot>()).count, 1)
    }
    func testBulkReconciliationRollsBackAndRepeatedSaveIsIdempotent() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        try store.transaction { state in
            state.ingredients = [.init(id: "vegetable", name: "Vegetable")]
            for id in ["lot-a", "lot-b"] {
                try InventoryEngine.purchase(state: &state, lot: .init(id: id, ingredientID: "vegetable", originalQuantity: 100, remainingQuantity: 100, confidence: .exact), operationID: "purchase-" + id)
            }
        }
        let before = store.state
        let operationIDs = ["lot-a": "reconcile-a", "lot-b": "reconcile-b"]
        XCTAssertThrowsError(try store.transaction { try BulkReconciler.apply(state: &$0, measured: ["lot-a": "80", "lot-b": "12abc"], reason: "Measured", operationIDs: operationIDs) })
        XCTAssertEqual(store.state, before)
        XCTAssertEqual(try AppStore(container: container).state, before)
        for _ in 0..<2 { try store.transaction { try BulkReconciler.apply(state: &$0, measured: ["lot-a": "80", "lot-b": "90"], reason: "Measured", operationIDs: operationIDs) } }
        XCTAssertEqual(store.state.lots.map(\.remainingQuantity), [80, 90])
        XCTAssertEqual(store.state.transactions.filter { $0.kind == .adjustment }.count, 2)
        XCTAssertEqual(try AppStore(container: container).state, store.state)
    }
    func testPersistenceFailureRollsBackSnapshotAndDoesNotPublish() throws {
        enum Failure: Error { case outOfSpace }
        let container = try AppStore.container(inMemory: true)
        let initial = try AppStore(container: container)
        try initial.transaction { $0.settings.displayName = "Original" }
        let failing = try AppStore(container: container, saveContext: { _ in throw Failure.outOfSpace })
        XCTAssertThrowsError(try failing.transaction { $0.settings.displayName = "Must not publish" })
        XCTAssertEqual(failing.state.settings.displayName, "Original")
        XCTAssertEqual(try AppStore(container: container).state.settings.displayName, "Original")
    }
    func testExistingStockAndShoppingPreferencesSurviveNativeStoreReload() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        try store.transaction { state in
            state.ingredients = [.init(id: "rice", name: "Rice", shoppingPreference: .init(unit: .g, minimumQuantity: 350, packageQuantity: 500, preferredStore: "Market"))]
            try InventoryEngine.addOpeningBalance(state: &state, lot: .init(id: "lot", ingredientID: "rice", remainingQuantity: 100, confidence: .estimated), operationID: "opening")
        }
        let reloaded = try AppStore(container: container)
        XCTAssertNil(reloaded.state.lots[0].originalQuantity); XCTAssertNil(reloaded.state.lots[0].purchaseDate)
        XCTAssertNil(reloaded.state.lots[0].price); XCTAssertEqual(reloaded.state.lots[0].remainingQuantity, 100)
        let preview = try ShoppingListPlanner.preview(state: reloaded.state)
        XCTAssertEqual(preview.needs[0].shortage, 250); XCTAssertEqual(preview.needs[0].suggestedPurchase, 500)
        XCTAssertEqual(preview.needs[0].preferredStore, "Market")
        XCTAssertFalse(reloaded.state.transactions.contains { $0.kind == .purchase })
    }
    func testNamedContainerDraftPersistsOnceWithoutRawDeductionOrConsumption() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        try store.transaction { state in
            state.ingredients = [.init(id: "food", name: "Synthetic food", nutrition: .init(calories: 100, protein: 20, carbohydrates: 0, fat: 2), source: "Synthetic test fixture")]
            try InventoryEngine.purchase(state: &state, lot: .init(id: "lot", ingredientID: "food", originalQuantity: 1000, remainingQuantity: 1000, confidence: .exact), operationID: "purchase")
            let line = RecipeIngredient(ingredientID: "food", quantity: 200)
            try InventoryEngine.prepare(state: &state, batch: .init(id: "batch", name: "Prepared food", actualIngredients: [line], originalPortions: 2, remainingPortions: 2, preparedQuantity: 200, remainingQuantity: 200, nutrition: NutritionEngine.estimate([line], ingredients: state.ingredients)), operationID: "prepare")
        }
        let before = store.state
        XCTAssertThrowsError(try store.transaction { try NativeContainerDraft.apply(state: &$0, batchID: "batch", containerID: "container", name: "Lunch box", amount: "12abc", byWeight: true, storage: "Freezer", operationID: "split") })
        XCTAssertEqual(store.state, before)
        for _ in 0..<2 { try store.transaction { try NativeContainerDraft.apply(state: &$0, batchID: "batch", containerID: "container", name: "Lunch box", amount: "75", byWeight: true, storage: "Freezer", operationID: "split") } }
        let reloaded = try AppStore(container: container)
        XCTAssertEqual(reloaded.state.batches.count, 2)
        XCTAssertEqual(reloaded.state.lots.first?.remainingQuantity, 800)
        XCTAssertTrue(reloaded.state.consumptions.isEmpty)
        XCTAssertEqual(reloaded.state.batches.first(where: { $0.id == "container" })?.name, "Lunch box")
        XCTAssertEqual(reloaded.state.batches.first(where: { $0.id == "container" })?.remainingQuantity, 75)
        XCTAssertEqual(reloaded.state.batches.first(where: { $0.id == "batch" })?.remainingQuantity, 125)
    }
}
