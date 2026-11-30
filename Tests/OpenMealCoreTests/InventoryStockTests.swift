import Foundation
import XCTest
@testable import OpenMealCore

final class InventoryStockTests: XCTestCase {
    private let ingredient = IngredientDefinition(id: "om-atta", name: "Whole wheat atta", basis: .asSold)
    private func fixture() -> StoreState {
        var state = StoreState()
        state.ingredients = [ingredient]
        state.recipes = [.init(id: "roti", name: "Roti", ingredients: [.init(ingredientID: ingredient.id, quantity: 75, basis: .asSold)])]
        state.plans = [.init(id: "plan", name: "Existing plan", startDate: "2026-12-01", endDate: "2026-12-01")]
        state.meals = [.init(id: "meal", planID: "plan", recipeID: "roti", name: "Roti", date: "2026-12-01", time: "12:00")]
        return state
    }
    private func pantryData() throws -> Data {
        try CoreJSON.encoder().encode(DocumentEnvelope(documentType: .pantry, documentID: "reported-pantry", payload: .init(ingredients: [ingredient], lots: [.init(id: "atta-lot", ingredientID: ingredient.id, originalQuantity: 5000, remainingQuantity: 5000, confidence: .estimated, status: "active")])))
    }
    func testImportedActiveEstimatedStockWorksWithoutRewritingRecordsOrHistory() throws {
        var state = fixture(); let before = state, data = try pantryData()
        _ = try PlanImporter.preview(data: data, state: state); XCTAssertEqual(state, before)
        _ = try PlanImporter.apply(data: data, state: &state)
        var expected = before; expected.lots = state.lots; expected.imports = state.imports
        XCTAssertEqual(state, expected); XCTAssertTrue(state.transactions.isEmpty)
        XCTAssertEqual(state.lots[0].status, "active"); XCTAssertEqual(state.lots[0].remainingQuantity, 5000)
        let needs = try PlanningEngine.shoppingNeeds(state: state, meals: state.meals)
        XCTAssertEqual(needs[0].available, 5000); XCTAssertEqual(needs[0].shortage, 0)
        XCTAssertTrue(needs[0].warnings.contains { $0.contains("estimated") })
        state = try DocumentExporter.restore(data: DocumentExporter.backup(state: state))
        let persisted = state
        XCTAssertTrue(try PlanImporter.apply(data: data, state: &state).isDuplicate); XCTAssertEqual(state, persisted)
        let batch = PreparedBatch(id: "batch", name: "Roti", actualIngredients: state.recipes[0].ingredients, mealID: "meal")
        try InventoryEngine.prepare(state: &state, batch: batch, operationID: "prepare")
        XCTAssertEqual(state.lots[0].remainingQuantity, 4925); XCTAssertEqual(state.lots[0].confidence, .estimated)
        XCTAssertEqual(state.lots[0].status, "active")
        let once = state; try InventoryEngine.prepare(state: &state, batch: batch, operationID: "prepare"); XCTAssertEqual(state, once)
        try InventoryEngine.reverse(state: &state, operationID: "prepare", reversalID: "undo")
        XCTAssertEqual(state.lots, persisted.lots); XCTAssertEqual(state.recipes, before.recipes)
        XCTAssertEqual(state.plans, before.plans); XCTAssertEqual(state.meals, before.meals); XCTAssertEqual(state.imports, persisted.imports)
    }
    func testActiveAndAvailableLotsShareFEFOAndEatingDoesNotUseRawStockAgain() throws {
        var state = fixture()
        state.lots = [.init(id: "first", ingredientID: ingredient.id, originalQuantity: 60, remainingQuantity: 60, confidence: .estimated, expiryDate: "2026-12-01", status: "active"), .init(id: "second", ingredientID: ingredient.id, originalQuantity: 100, remainingQuantity: 100, confidence: .exact, expiryDate: "2026-12-05")]
        XCTAssertEqual(try PlanningEngine.shoppingNeeds(state: state, meals: state.meals)[0].available, 160)
        try InventoryEngine.prepare(state: &state, batch: .init(id: "batch", name: "Roti", actualIngredients: state.recipes[0].ingredients), operationID: "prepare")
        XCTAssertEqual(state.lots.map(\.remainingQuantity), [0, 85])
        XCTAssertEqual(state.transactions.filter { $0.kind == .preparation }.map(\.lotID), ["first", "second"])
        let raw = state.lots
        try InventoryEngine.consume(state: &state, batchID: "batch", portions: Decimal(string: "0.5")!, mealID: nil, operationID: "eat")
        XCTAssertEqual(state.lots, raw)
    }
    func testExactEstimatedAndUnknownQuantitiesRemainDistinct() {
        let exact = InventoryLot(ingredientID: ingredient.id, remainingQuantity: 5000, confidence: .exact)
        let estimated = InventoryLot(ingredientID: ingredient.id, remainingQuantity: 5000, confidence: .estimated, status: "active")
        let unknown = InventoryLot(ingredientID: ingredient.id, confidence: .unknown, status: "active")
        let verified = InventoryStock.summary(for: ingredient, lots: [exact])
        XCTAssertEqual(verified.knownQuantity, 5000); XCTAssertFalse(verified.hasEstimatedQuantity)
        XCTAssertEqual(verified.groups[0].exactQuantity, 5000)
        let approximate = InventoryStock.summary(for: ingredient, lots: [estimated])
        XCTAssertEqual(approximate.knownQuantity, 5000); XCTAssertTrue(approximate.hasEstimatedQuantity)
        XCTAssertEqual(approximate.groups[0].estimatedQuantity, 5000)
        let unmeasured = InventoryStock.summary(for: ingredient, lots: [unknown])
        XCTAssertTrue(unmeasured.hasUnknownQuantity); XCTAssertTrue(unmeasured.hasStock)
        XCTAssertTrue(unmeasured.groups.isEmpty); XCTAssertEqual(unmeasured.unknownLotIDs, [unknown.id])
    }
    func testMultipleLotsConvertKnownUnitsAndKeepUnknownAdditionalStock() {
        let lots: [InventoryLot] = [.init(id: "kg", ingredientID: ingredient.id, remainingQuantity: 2, unit: .kg, confidence: .estimated, status: "active"), .init(id: "g", ingredientID: ingredient.id, remainingQuantity: 3000, confidence: .exact), .init(id: "unknown", ingredientID: ingredient.id, status: "active"), .init(id: "excluded", ingredientID: ingredient.id, remainingQuantity: 50000, confidence: .exact, status: "inactive"), .init(id: "zero", ingredientID: ingredient.id, remainingQuantity: 0, confidence: .estimated), .init(id: "other", ingredientID: "other", remainingQuantity: 999, confidence: .exact)]
        let before = lots, stock = InventoryStock.summary(for: ingredient, lots: lots)
        XCTAssertEqual(stock.groups.count, 1); XCTAssertEqual(stock.groups[0].unit, .g)
        XCTAssertEqual(stock.groups[0].exactQuantity, 3000); XCTAssertEqual(stock.groups[0].estimatedQuantity, 2000)
        XCTAssertEqual(stock.knownQuantity, 5000); XCTAssertEqual(stock.unknownLotIDs, ["unknown"])
        XCTAssertTrue(stock.hasEstimatedQuantity); XCTAssertTrue(stock.hasUnknownQuantity); XCTAssertEqual(lots, before)
    }
    func testUnknownQuantityWarnsAndCannotBeAllocatedOrChangedOnFailure() throws {
        var state = fixture(); state.lots = [.init(id: "unknown", ingredientID: ingredient.id, status: "active")]
        let before = state, need = try PlanningEngine.shoppingNeeds(state: state, meals: state.meals)[0]
        XCTAssertEqual(need.available, 0); XCTAssertEqual(need.shortage, 75)
        XCTAssertTrue(need.warnings.contains { $0.contains("Unknown stock") })
        XCTAssertThrowsError(try InventoryEngine.prepare(state: &state, batch: .init(id: "batch", name: "Roti", actualIngredients: state.recipes[0].ingredients), operationID: "prepare"))
        XCTAssertEqual(state, before)
    }
    func testEmptyAndUnusableLotsDoNotBecomeStockAndStatusAliasesDoNotRewriteData() {
        for status in ["inactive", "consumed", "spoiled", "archived", "reserved", "future-status"] {
            let lot = InventoryLot(ingredientID: ingredient.id, remainingQuantity: 5000, confidence: .exact, status: status)
            XCTAssertFalse(InventoryStock.summary(for: ingredient, lots: [lot]).hasStock, status)
        }
        let empty = [InventoryLot(ingredientID: ingredient.id, remainingQuantity: 0, confidence: .exact), InventoryLot(ingredientID: ingredient.id, remainingQuantity: 0, confidence: .estimated, status: "active")]
        XCTAssertFalse(InventoryStock.summary(for: ingredient, lots: empty).hasStock)
        for status in ["active", "available", " ACTIVE ", "Available"] {
            let lot = InventoryLot(ingredientID: ingredient.id, remainingQuantity: 1, confidence: .exact, status: status)
            XCTAssertEqual(InventoryStock.summary(for: ingredient, lots: [lot]).knownQuantity, 1)
            XCTAssertEqual(lot.status, status)
        }
    }
    func testMissingConversionKeepsSeparateGroupsAndForecastMatchesCooking() throws {
        var state = fixture()
        state.lots = [.init(id: "g", ingredientID: ingredient.id, remainingQuantity: 100, confidence: .estimated, status: "active"), .init(id: "pieces", ingredientID: ingredient.id, remainingQuantity: 2, unit: .count, confidence: .exact, status: "active")]
        let stock = InventoryStock.summary(for: ingredient, lots: state.lots)
        XCTAssertEqual(stock.knownQuantity, 100); XCTAssertEqual(stock.groups.count, 2); XCTAssertEqual(stock.unconvertedUnits, [.count])
        let need = try PlanningEngine.shoppingNeeds(state: state, meals: state.meals)[0]
        XCTAssertEqual(need.available, 100); XCTAssertEqual(need.shortage, 0)
        XCTAssertTrue(need.warnings.contains { $0.contains("conversion") })
        var selected = state; var line = state.recipes[0].ingredients[0]; line.lotID = "pieces"
        XCTAssertThrowsError(try InventoryEngine.prepare(state: &selected, batch: .init(id: "manual", name: "Roti", actualIngredients: [line]), operationID: "manual"))
        XCTAssertEqual(selected, state)
        try InventoryEngine.prepare(state: &state, batch: .init(id: "batch", name: "Roti", actualIngredients: state.recipes[0].ingredients), operationID: "prepare")
        XCTAssertEqual(state.lots.map(\.remainingQuantity), [25, 2])
    }
    func testAvailabilityConvertsDirectlyToTheRequestedRecipeUnit() throws {
        let food = IngredientDefinition(id: "food", name: "Food", defaultUnit: .ml, densityGramsPerML: 3)
        let lot = InventoryLot(ingredientID: food.id, remainingQuantity: 1, confidence: .exact, status: "active")
        let stock = InventoryStock.summary(for: food, lots: [lot], unit: .g)
        XCTAssertEqual(stock.knownQuantity, 1)
        var state = StoreState(); state.ingredients = [food]; state.lots = [lot]
        try InventoryEngine.prepare(state: &state, batch: .init(name: "Food", actualIngredients: [.init(ingredientID: food.id, quantity: 1)]), operationID: "prepare")
        XCTAssertEqual(state.lots[0].remainingQuantity, 0)
    }
    func testExpiryUsesTheSameStockStatusAndEmptyQuantityPolicy() throws {
        var state = fixture(); state.settings.reminderCategories = ["expiry"]
        state.lots = [.init(id: "active", ingredientID: ingredient.id, remainingQuantity: 5000, confidence: .estimated, expiryDate: "2026-12-01", status: "active"), .init(id: "empty", ingredientID: ingredient.id, remainingQuantity: 0, confidence: .exact, expiryDate: "2026-12-01"), .init(id: "inactive", ingredientID: ingredient.id, remainingQuantity: 10, confidence: .exact, expiryDate: "2026-12-01", status: "inactive"), .init(id: "unknown", ingredientID: ingredient.id, expiryDate: "2026-12-01", status: "active")]
        let reminders = try ReminderPlanner.schedule(state: state, now: DateRules.instant(date: "2026-11-30", time: "12:00", timeZone: state.settings.timeZone))
        XCTAssertEqual(Set(reminders.map(\.id)), ["openmeal.expiry.active", "openmeal.expiry.unknown"])
    }
}
