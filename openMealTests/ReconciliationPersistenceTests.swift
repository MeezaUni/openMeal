import XCTest
import SwiftData
import OpenMealCore
@testable import openMeal

@MainActor final class ReconciliationPersistenceTests: XCTestCase {
    func testReviewedReconciliationDefrostCookEatAndRelaunchDoNotDeductRawTwice() throws {
        let container=try AppStore.container(inMemory: true)
        let store=try AppStore(container: container)
        let fixture=try fixture()
        try store.restore(fixture.state)
        let data=try CoreJSON.encoder().encode(fixture.request)
        _ = try DataReconciliation.preview(data: data, state: store.state)
        XCTAssertEqual(store.state, fixture.state, "Preview must not change the database")
        try store.transaction { _ = try DataReconciliation.apply(data: data, state: &$0) }
        let restored=try AppStore(container: container)
        XCTAssertEqual(restored.state.lots.first { $0.id == "chicken-lot" }?.remainingQuantity, 0)
        XCTAssertEqual(restored.state.lots.first { $0.id == "bread-lot" }?.unit, .g)
        XCTAssertEqual(restored.state.lots.first { $0.id == "batter-lot" }?.remainingQuantity, 0)
        XCTAssertEqual(restored.state.batches.filter { $0.parentBatchID == nil }.count, 1)
        XCTAssertEqual(restored.state.batches.filter { $0.portionID != nil }.count, 2)
        XCTAssertTrue(restored.state.batches.filter { $0.portionID != nil }.allSatisfy { $0.preparedQuantity == nil })
        XCTAssertTrue(restored.state.tasks.first { $0.id == "marinate" }!.completed)
        XCTAssertTrue(restored.state.consumptions.isEmpty)
        let once=restored.state
        try restored.transaction { XCTAssertTrue(try DataReconciliation.apply(data: data, state: &$0).isDuplicate) }
        XCTAssertEqual(restored.state, once)
        try restored.transaction { try PreparationTasks.complete(state: &$0, taskID: "defrost", operationID: "defrost") }
        let thawed=try AppStore(container: container)
        XCTAssertEqual(thawed.state.batches.first { $0.portionID == "portion-two" }?.storage, "Refrigerator")
        XCTAssertTrue(thawed.state.consumptions.isEmpty)
        let recipe=try XCTUnwrap(thawed.state.recipes.first { $0.id == "daily" })
        let uses=try BatchPlanning.uses(for: recipe, servings: 1, mealID: "meal-two", state: thawed.state)
        try thawed.transaction { state in
            try InventoryEngine.prepare(state: &state, batch: .init(id: "cooked", name: "Cooked meal", recipeSnapshot: recipe, actualIngredients: recipe.ingredients, mealID: "meal-two", batchInputs: uses), operationID: "cook")
        }
        XCTAssertTrue(thawed.state.consumptions.isEmpty)
        XCTAssertEqual(thawed.state.lots.first { $0.id == "bread-lot" }?.remainingQuantity, 380)
        XCTAssertEqual(thawed.state.lots.first { $0.id == "chicken-lot" }?.remainingQuantity, 0)
        XCTAssertEqual(thawed.state.batches.first { $0.id == "cooked" }?.nutrition.values.calories, 200)
        try thawed.transaction { try InventoryEngine.consume(state: &$0, batchID: "cooked", portions: 1, mealID: "meal-two", operationID: "eat") }
        let eaten=try AppStore(container: container)
        XCTAssertEqual(eaten.state.consumptions.count, 1)
        XCTAssertEqual(eaten.state.consumptions[0].nutrition.values.calories, 200)
        XCTAssertEqual(eaten.state.batches.first { $0.portionID == "portion-one" }?.remainingPortions, 1)
        XCTAssertEqual(eaten.state.lots.first { $0.id == "chicken-lot" }?.remainingQuantity, 0)
        XCTAssertEqual(try DocumentExporter.restore(data: DocumentExporter.backup(state: eaten.state)), eaten.state)
    }

    func testFailedReconciliationSaveRetainsOldStateAndSnapshot() throws {
        let container=try AppStore.container(inMemory: true)
        let original=try AppStore(container: container)
        let fixture=try fixture(); try original.restore(fixture.state)
        let failing=try AppStore(container: container, saveContext: { _ in throw DomainError("Synthetic save failure") })
        let data=try CoreJSON.encoder().encode(fixture.request)
        XCTAssertThrowsError(try failing.transaction { _ = try DataReconciliation.apply(data: data, state: &$0) })
        XCTAssertEqual(failing.state, fixture.state)
        XCTAssertEqual(try AppStore(container: container).state, fixture.state)
    }

    private func fixture() throws -> (state: StoreState, request: DataReconciliationRequest) {
        var state=StoreState()
        state.ingredients=[.init(id: "chicken", name: "Synthetic chicken", nutrition: .init(calories: 100, protein: 20, carbohydrates: 0, fat: 2), source: "Synthetic reference"), .init(id: "bread", name: "Synthetic bread", defaultUnit: .count, referenceQuantity: 1, referenceUnit: .count), .init(id: "batter", name: "Synthetic batter")]
        state.lots=[.init(id: "chicken-lot", ingredientID: "chicken", originalQuantity: 360, remainingQuantity: 360, confidence: .exact), .init(id: "bread-lot", ingredientID: "bread", remainingQuantity: 400, unit: .count, confidence: .exact), .init(id: "batter-lot", ingredientID: "batter", originalQuantity: 1000, remainingQuantity: 1000, confidence: .exact)]
        let raw=Recipe(id: "raw", name: "Synthetic marinade", servings: 2, ingredients: [.init(ingredientID: "chicken", quantity: 360)], stage: .rawMarinated, rawProteinIngredientID: "chicken")
        let daily=Recipe(id: "daily", name: "Synthetic chicken with bread", ingredients: [.init(ingredientID: "bread", quantity: 1, unit: .count, basis: .raw)], batchInputs: [.init(id: "raw-input", recipeID: "raw", portions: 1, requirementID: "requirement")])
        state.recipes=[raw,daily]
        state.plans=[.init(id: "plan", name: "Synthetic plan", startDate: "2026-12-01", endDate: "2026-12-02")]
        state.meals=[.init(id: "meal-one", planID: "plan", recipeID: "daily", name: "Meal one", date: "2026-12-01", time: "12:00", portionIDs: ["portion-one"]), .init(id: "meal-two", planID: "plan", recipeID: "daily", name: "Meal two", date: "2026-12-02", time: "12:00", portionIDs: ["portion-two"])]
        state.tasks=[.init(id: "marinate", planID: "plan", title: "Already physically prepared", kind: "marinate", date: "2026-11-30", time: "22:00", completed: true, recipeID: "raw", batchRequirementID: "requirement"), .init(id: "defrost", planID: "plan", mealID: "meal-two", title: "Defrost portion two", kind: "defrost", date: "2026-12-01", time: "21:00", portionID: "portion-two", fromStorage: "Freezer", toStorage: "Refrigerator")]
        state.batchRequirements=[.init(id: "requirement", recipeID: "raw", servings: 2, mealIDs: ["meal-one","meal-two"], portions: [.init(id: "portion-one", mealID: "meal-one", rawProteinGrams: 180, storage: "Refrigerator"), .init(id: "portion-two", mealID: "meal-two", rawProteinGrams: 180, storage: "Freezer")], preparationTaskID: "marinate")]
        state.schemaVersion=2
        var bread=state.ingredients[1]; bread.defaultUnit = .g; bread.referenceQuantity=100; bread.referenceUnit = .g
        bread.nutrition = .init(calories: 100, protein: 0, carbohydrates: 25, fat: 0); bread.source="Synthetic gram-based reference"
        var revisedDaily=daily; revisedDaily.revision=2; revisedDaily.ingredients[0].quantity=20; revisedDaily.ingredients[0].unit = .g
        var revisedPlan=state.plans[0]; revisedPlan.revision=2
        let revisedTasks=state.tasks.map { task in var value=task; if value.id == "marinate" { value.completed=false }; return value }
        let planDocument=DocumentEnvelope(documentType: .mealPlan, documentID: "synthetic-plan-revision", revision: 2, compatibility: .init(minimumReaderVersion: 2), payload: .init(plan: revisedPlan, recipes: [revisedDaily], meals: state.meals, tasks: revisedTasks, batchRequirements: state.batchRequirements))
        var batter=state.ingredients[2]; batter.archived=true
        let preparedAt=try DateRules.instant(date: "2026-11-30", time: "22:30", timeZone: "Asia/Kolkata")
        let batch=PreparedBatch(id: "raw-batch", name: "Already prepared marinade", recipeSnapshot: raw, actualIngredients: raw.ingredients, preparedAt: preparedAt, originalPortions: 2, remainingPortions: 2, requirementID: "requirement", stage: .rawMarinated, portionRecords: [.init(id: "portion-one", storage: "Refrigerator"), .init(id: "portion-two", storage: "Freezer")], preparationTaskID: "marinate")
        let request=DataReconciliationRequest(id: "synthetic-reconciliation", expectedStates: [state], ingredientCorrections: [bread,batter], lotCorrections: [.init(lotID: "bread-lot", originalQuantity: 400, remainingQuantity: 400, unit: .g, confidence: .exact, reason: "User confirmed grams")], planDocument: planDocument, preparations: [.init(batch: batch, operationID: "record-actual-preparation")], wastes: [.init(lotID: "batter-lot", quantity: 1000, unit: .g, reason: "User confirmed discard", operationID: "discard-batter")])
        try PlanImporter.validateState(state)
        return (state,request)
    }
}
