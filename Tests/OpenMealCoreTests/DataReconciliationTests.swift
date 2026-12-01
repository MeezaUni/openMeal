import Foundation
import XCTest
@testable import OpenMealCore

final class DataReconciliationTests: XCTestCase {
    func testSameIdentityUnitCorrectionPreservesHistoricalPurchaseAndIsReversible() throws {
        var state = StoreState(); state.ingredients = [.init(id: "bread", name: "Bread")]
        try InventoryEngine.purchase(state: &state, lot: .init(id: "lot", ingredientID: "bread", originalQuantity: 400, remainingQuantity: 400, unit: .count, confidence: .exact), operationID: "purchase")
        let history = state.transactions; let receipt = state.receipts[0]
        let correction = LotQuantityCorrection(lotID: "lot", originalQuantity: 400, remainingQuantity: 400, unit: .g, confidence: .exact, reason: "User confirmed 400 grams, not slices")
        try InventoryEngine.correctLotQuantityUnit(state: &state, correction: correction, operationID: "correction")
        XCTAssertEqual(state.lots.count, 1); XCTAssertEqual(state.lots[0].unit, .g); XCTAssertEqual(state.lots[0].remainingQuantity, 400)
        XCTAssertEqual(Array(state.transactions.prefix(history.count)), history); XCTAssertEqual(state.receipts[0], receipt)
        let once = state; try InventoryEngine.correctLotQuantityUnit(state: &state, correction: correction, operationID: "correction"); XCTAssertEqual(state, once)
        try InventoryEngine.reverse(state: &state, operationID: "correction", reversalID: "undo")
        XCTAssertEqual(state.lots[0].unit, .count)
    }

    func testEstimatedReconciliationRetainsConfidence() throws {
        var state = StoreState(); state.ingredients = [.init(id: "lemon", name: "Whole lemon")]
        state.lots = [.init(id: "lot", ingredientID: "lemon", remainingQuantity: 200, confidence: .exact)]
        try InventoryEngine.reconcile(state: &state, lotID: "lot", actualQuantity: 75, confidence: .estimated, reason: "User estimated remaining whole lemons", operationID: "estimate")
        XCTAssertEqual(state.lots[0].confidence, .estimated); XCTAssertEqual(state.lots[0].remainingQuantity, 75)
    }

    func testEstimatedPreparationUsageMakesRemainingStockEstimated() throws {
        var state=StoreState(); state.ingredients=[.init(id: "spice", name: "Spice")]
        state.lots=[.init(id: "lot", ingredientID: "spice", remainingQuantity: 100, confidence: .exact)]
        let line=RecipeIngredient(ingredientID: "spice", quantity: 7, quantityConfidence: .estimated)
        try InventoryEngine.prepare(state: &state, batch: .init(id: "used", name: "Followed estimate", actualIngredients: [line]), operationID: "prepare")
        XCTAssertEqual(state.lots[0].remainingQuantity, 93); XCTAssertEqual(state.lots[0].confidence, .estimated)
        XCTAssertTrue(InventoryStock.summary(for: state.ingredients[0], lots: state.lots).hasEstimatedQuantity)
        try InventoryEngine.reverse(state: &state, operationID: "prepare", reversalID: "undo")
        XCTAssertEqual(state.lots[0].confidence, .exact); XCTAssertEqual(state.lots[0].remainingQuantity, 100)
    }

    func testHistoricalUnknownWholeDebitPreservesEdibleNutritionAndDoesNotGuessStock() throws {
        var state = StoreState(); state.ingredients = [.init(id: "lemon", name: "Whole lemon", nutrition: .init(calories: 20), source: "Synthetic juice reference")]
        state.lots = [.init(id: "whole", ingredientID: "lemon", originalQuantity: 200, remainingQuantity: 200, confidence: .exact)]
        let line = RecipeIngredient(ingredientID: "lemon", quantity: 18, lotID: "whole", requiresStockMeasurement: true, stockDeductionPending: true, stockDeductionReason: "Historical juice prepared; whole fruit weights were not recorded", quantityConfidence: .estimated)
        let date = try DateRules.instant(date: "2026-11-30", time: "22:30", timeZone: "Asia/Kolkata")
        let batch = PreparedBatch(id: "raw", name: "Raw", actualIngredients: [line], preparedAt: date, stage: .rawMarinated)
        try InventoryEngine.prepare(state: &state, batch: batch, operationID: "historical", allowPendingStockReconciliation: true)
        XCTAssertNil(state.lots[0].remainingQuantity); XCTAssertEqual(state.lots[0].confidence, .unknown)
        XCTAssertEqual(state.batches[0].nutrition.values.calories, Decimal(string: "3.6"))
        XCTAssertTrue(state.transactions.allSatisfy { $0.quantity == 0 && $0.kind == .adjustment && $0.timestamp == date })
        XCTAssertTrue(state.consumptions.isEmpty)
        try InventoryEngine.reverse(state: &state, operationID: "historical", reversalID: "undo")
        XCTAssertEqual(state.lots[0].remainingQuantity, 200); XCTAssertTrue(state.batches.isEmpty)
    }

    func testLaterPendingDebitBlocksRestoringFalselyKnownWholeStock() throws {
        var state=StoreState(); state.ingredients=[.init(id: "lemon", name: "Whole lemons")]
        state.lots=[.init(id: "lot", ingredientID: "lemon", remainingQuantity: 200, confidence: .exact)]
        let line=RecipeIngredient(ingredientID: "lemon", quantity: 18, lotID: "lot", requiresStockMeasurement: true, stockDeductionPending: true, stockDeductionReason: "Whole weight unrecorded")
        try InventoryEngine.prepare(state: &state, batch: .init(id: "one", name: "One", actualIngredients: [line]), operationID: "first", allowPendingStockReconciliation: true)
        try InventoryEngine.prepare(state: &state, batch: .init(id: "two", name: "Two", actualIngredients: [line]), operationID: "second", allowPendingStockReconciliation: true)
        let both=state
        XCTAssertThrowsError(try InventoryEngine.reverse(state: &state, operationID: "first", reversalID: "unsafe")); XCTAssertEqual(state, both)
        try InventoryEngine.reverse(state: &state, operationID: "second", reversalID: "undo-second")
        XCTAssertNil(state.lots[0].remainingQuantity)
        try InventoryEngine.reconcile(state: &state, lotID: "lot", actualQuantity: 90, reason: "Remaining whole fruit measured", operationID: "measure")
        XCTAssertThrowsError(try InventoryEngine.reverse(state: &state, operationID: "first", reversalID: "unsafe-measured"))
        try InventoryEngine.reverse(state: &state, operationID: "measure", reversalID: "undo-measure")
        try InventoryEngine.reverse(state: &state, operationID: "first", reversalID: "undo-first")
        XCTAssertEqual(state.lots[0].remainingQuantity, 200)
    }

    func testOrdinaryPreparationCannotSkipPendingStockAndFutureHistoricalClaimIsRejected() throws {
        var state=StoreState(); state.ingredients=[.init(id: "lemon", name: "Whole lemon")]
        state.lots=[.init(id: "lot", ingredientID: "lemon", remainingQuantity: 200, confidence: .exact)]
        let line=RecipeIngredient(ingredientID: "lemon", quantity: 18, lotID: "lot", requiresStockMeasurement: true, stockDeductionPending: true, stockDeductionReason: "Historical source stock unmeasured")
        let ordinary=PreparedBatch(id: "ordinary", name: "Ordinary", actualIngredients: [line])
        let before=state
        XCTAssertThrowsError(try InventoryEngine.prepare(state: &state, batch: ordinary, operationID: "ordinary"))
        var future=ordinary; future.preparedAt = .now.addingTimeInterval(3600)
        XCTAssertThrowsError(try InventoryEngine.prepare(state: &state, batch: future, operationID: "future", allowPendingStockReconciliation: true))
        XCTAssertEqual(state, before)
    }

    func testPendingDebitRequiresSelectedLotAndReasonAndRejectsMeasuredContradiction() throws {
        var state = StoreState(); state.ingredients = [.init(id: "lemon", name: "Whole lemon")]
        state.lots = [.init(id: "lot", ingredientID: "lemon", remainingQuantity: 200, confidence: .exact)]
        for line in [RecipeIngredient(ingredientID: "lemon", quantity: 18, requiresStockMeasurement: true, stockDeductionPending: true), RecipeIngredient(ingredientID: "lemon", quantity: 18, lotID: "lot", requiresStockMeasurement: true, stockQuantity: 50, stockDeductionPending: true, stockDeductionReason: "Conflicting") ] {
            let before = state
            XCTAssertThrowsError(try InventoryEngine.prepare(state: &state, batch: .init(name: "Invalid", actualIngredients: [line]), operationID: UUID().uuidString, allowPendingStockReconciliation: true))
            XCTAssertEqual(state, before)
        }
    }

    func testGuardedReconciliationPreviewApplyAndRepeatPreserveConsumptionAndPhotos() throws {
        var state = StoreState(); state.ingredients = [.init(id: "bread", name: "Bread", defaultUnit: .count, imageID: "photo")]
        state.images = [.init(id: "photo", fileName: "local-name.jpg", byteCount: 123)]
        state.lots = [.init(id: "lot", ingredientID: "bread", remainingQuantity: 400, unit: .count, confidence: .exact)]
        var expected = state; expected.images[0].fileName = "old-name.jpg"
        var ingredient = state.ingredients[0]; ingredient.defaultUnit = .g; ingredient.imageID = nil
        let request = DataReconciliationRequest(id: "reconcile", expectedStates: [expected], ingredientCorrections: [ingredient], lotCorrections: [.init(lotID: "lot", originalQuantity: 400, remainingQuantity: 400, unit: .g, confidence: .exact, reason: "Confirmed mass")])
        let data = try CoreJSON.encoder().encode(request); let before = state
        let preview = try DataReconciliation.preview(data: data, state: state)
        XCTAssertFalse(preview.isDuplicate); XCTAssertEqual(state, before)
        try DataReconciliation.apply(data: data, state: &state)
        XCTAssertEqual(state.ingredients[0].defaultUnit, .g); XCTAssertEqual(state.ingredients[0].imageID, "photo")
        XCTAssertEqual(state.images, before.images); XCTAssertTrue(state.consumptions.isEmpty)
        let once = state; XCTAssertTrue(try DataReconciliation.apply(data: data, state: &state).isDuplicate); XCTAssertEqual(state, once)
        XCTAssertEqual(try DocumentExporter.restore(data: DocumentExporter.backup(state: state)), state)
        var changed = request; changed.lotCorrections[0].remainingQuantity = 399
        XCTAssertThrowsError(try DataReconciliation.apply(data: CoreJSON.encoder().encode(changed), state: &state)); XCTAssertEqual(state, once)
    }

    func testChangedBaselineAndLateFailureRollBackEntireReconciliation() throws {
        var state = StoreState(); state.ingredients = [.init(id: "food", name: "Food")]
        state.lots = [.init(id: "lot", ingredientID: "food", remainingQuantity: 10, confidence: .exact)]
        let before = state
        let bad = DataReconciliationRequest(id: "bad", expectedStates: [state], lotCorrections: [.init(lotID: "lot", originalQuantity: nil, remainingQuantity: 9, unit: .g, confidence: .exact, reason: "Correction")], preparations: [.init(batch: .init(id: "batch", name: "Too much", actualIngredients: [.init(ingredientID: "food", quantity: 100)]), operationID: "prepare")])
        XCTAssertThrowsError(try DataReconciliation.apply(data: CoreJSON.encoder().encode(bad), state: &state)); XCTAssertEqual(state, before)
        var stale = before; stale.lots[0].remainingQuantity = 11
        let request = DataReconciliationRequest(id: "stale", expectedStates: [stale])
        XCTAssertThrowsError(try DataReconciliation.apply(data: CoreJSON.encoder().encode(request), state: &state)); XCTAssertEqual(state, before)
    }

    func testLegacyTaskTimeCanBeRevisedBeforeActualHistoricalPreparation() throws {
        var state=StoreState()
        state.ingredients=[.init(id: "chicken", name: "Chicken")]
        state.lots=[.init(id: "lot", ingredientID: "chicken", remainingQuantity: 700, confidence: .exact)]
        state.recipes=[.init(id: "raw", name: "Tandoori", servings: 4, ingredients: [.init(ingredientID: "chicken", quantity: 700)], stage: .rawMarinated, rawProteinIngredientID: "chicken")]
        state.plans=[.init(id: "plan", name: "Week", startDate: "2026-12-01", endDate: "2026-12-07")]
        state.tasks=[.init(id: "task", planID: "plan", title: "Legacy row tap", kind: "marinate", date: "2026-11-30", time: "19:00", completed: true)]
        state.schemaVersion=2
        let revised=PreparationTask(id: "task", planID: "plan", title: "Tandoori prepared during reported 22:00–23:30 interval", kind: "marinate", date: "2026-11-30", time: "22:00", recipeID: "raw")
        var plan=state.plans[0]; plan.revision=2
        let document=DocumentEnvelope(documentType: .mealPlan, documentID: "plan-doc", revision: 2, compatibility: .init(minimumReaderVersion: 2), payload: .init(plan: plan, tasks: [revised]))
        let batch=PreparedBatch(id: "actual", name: "Actual completed tandoori", recipeSnapshot: state.recipes[0], actualIngredients: state.recipes[0].ingredients, originalPortions: 4, remainingPortions: 4, stage: .rawMarinated, preparationTaskID: "task")
        let request=DataReconciliationRequest(id: "reconcile-time", expectedStates: [state], planDocument: document, preparations: [.init(batch: batch, operationID: "actual-prep")])
        try DataReconciliation.apply(data: CoreJSON.encoder().encode(request), state: &state)
        XCTAssertEqual(state.tasks[0].time, "22:00"); XCTAssertTrue(state.tasks[0].completed)
        XCTAssertEqual(state.tasks[0].completionOperationID, "actual-prep")
        XCTAssertEqual(state.lots[0].remainingQuantity, 0); XCTAssertTrue(state.consumptions.isEmpty)
        XCTAssertTrue(state.receipts.contains { $0.id == "actual-prep.reopenLegacy" })
    }

    func testDiscardedArchivedBatterIsWasteAndNeverConsumptionOrShopping() throws {
        var state=StoreState()
        state.ingredients=[.init(id: "batter", name: "Dosa batter")]
        state.lots=[.init(id: "batter-lot", ingredientID: "batter", originalQuantity: 1000, remainingQuantity: 1000, confidence: .exact)]
        state.recipes=[.init(id: "unused-dosa", name: "Unused dosa", ingredients: [.init(ingredientID: "batter", quantity: 100)])]
        var ingredient=state.ingredients[0]; ingredient.archived=true
        var recipe=state.recipes[0]; recipe.archived=true; recipe.revision=2
        let document=DocumentEnvelope(documentType: .mealPlan, documentID: "replacement-plan", payload: .init(plan: .init(id: "plan", name: "Replacement plan", startDate: "2026-12-01", endDate: "2026-12-07"), recipes: [recipe]))
        let request=DataReconciliationRequest(id: "discard-batter", expectedStates: [state], ingredientCorrections: [ingredient], planDocument: document, wastes: [.init(lotID: "batter-lot", quantity: 1000, unit: .g, reason: "User confirmed discard; do not consume", operationID: "discard")])
        let data=try CoreJSON.encoder().encode(request)
        try DataReconciliation.apply(data: data, state: &state)
        XCTAssertEqual(state.lots[0].remainingQuantity, 0); XCTAssertTrue(state.ingredients[0].archived); XCTAssertTrue(state.recipes[0].archived)
        XCTAssertTrue(state.consumptions.isEmpty); XCTAssertTrue(state.shopping.isEmpty)
        XCTAssertEqual(state.transactions.filter { $0.kind == .spoilage }.map(\.quantity), [-1000])
        let once=state; XCTAssertTrue(try DataReconciliation.apply(data: data, state: &state).isDuplicate); XCTAssertEqual(state, once)
        try InventoryEngine.reverse(state: &state, operationID: "discard", reversalID: "undo-discard")
        XCTAssertEqual(state.lots[0].remainingQuantity, 1000); XCTAssertTrue(state.consumptions.isEmpty)
    }
}
