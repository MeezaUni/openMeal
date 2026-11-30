import Foundation
import XCTest
@testable import OpenMealCore

final class WorkflowRevisionTests: XCTestCase {
    private func document(revision: Int = 1, reader: Int = 2, recipes: [Recipe], tasks: [PreparationTask] = [], requirements: [BatchRequirement] = []) throws -> Data {
        let meal = ScheduledMeal(id: "meal", planID: "plan", recipeID: "daily", name: "Daily", date: "2026-12-01", time: "12:00")
        return try CoreJSON.encoder().encode(DocumentEnvelope(documentType: .mealPlan, documentID: "document", revision: revision, createdAt: Date(timeIntervalSince1970: 0), compatibility: .init(minimumReaderVersion: reader), payload: .init(plan: .init(id: "plan", revision: revision, name: "Week", startDate: "2026-12-01", endDate: "2026-12-07"), recipes: recipes, meals: [meal], tasks: tasks, batchRequirements: requirements)))
    }
    private var recipes: [Recipe] { [.init(id: "marinade", name: "Marinade", stage: .rawMarinated), .init(id: "daily", name: "Daily", batchInputs: [.init(id: "input", recipeID: "marinade", portions: 1, requirementID: "requirement")])] }
    private var requirements: [BatchRequirement] { [.init(id: "requirement", recipeID: "marinade", servings: 1, mealIDs: ["meal"], portions: [.init(id: "portion", mealID: "meal", rawProteinGrams: 150)])] }
    func testFeatureImportRequiresReaderTwoAndNeverCreatesStock() throws {
        var state = StoreState()
        XCTAssertThrowsError(try PlanImporter.apply(data: document(reader: 1, recipes: recipes, requirements: requirements), state: &state))
        let data = try document(recipes: recipes, requirements: requirements)
        let before = state
        _ = try PlanImporter.preview(data: data, state: state)
        XCTAssertEqual(state, before)
        _ = try PlanImporter.apply(data: data, state: &state)
        XCTAssertEqual(state.schemaVersion, 2)
        XCTAssertTrue(state.batches.isEmpty); XCTAssertTrue(state.lots.isEmpty); XCTAssertTrue(state.transactions.isEmpty)
        XCTAssertTrue(try PlanImporter.apply(data: data, state: &state).isDuplicate)
        let backup = try DocumentExporter.backup(state: state)
        XCTAssertEqual(try CoreJSON.decoder().decode(DocumentEnvelope.self, from: backup).compatibility.minimumReaderVersion, 2)
        XCTAssertEqual(try DocumentExporter.restore(data: backup), state)
    }
    func testRevisionPreservesPhotoCompletedTaskAndPersonalState() throws {
        var state = StoreState()
        let initial = Recipe(id: "daily", name: "Daily", imageID: "photo")
        _ = try PlanImporter.apply(data: document(reader: 1, recipes: [initial]), state: &state)
        let completed = PreparationTask(id: "done", planID: "plan", title: "Earlier task", date: "2026-12-01", time: "08:00", completed: true)
        state.tasks = [completed]
        state.settings.displayName = "Local profile"
        state.images = [.init(id: "photo", fileName: "photo.jpg", byteCount: 10)]
        state.ingredients = [.init(id: "food", name: "Food")]
        try InventoryEngine.purchase(state: &state, lot: .init(id: "lot", ingredientID: "food", originalQuantity: 200, remainingQuantity: 200, confidence: .exact), operationID: "purchase")
        let before = state
        let data = try document(revision: 2, reader: 1, recipes: [.init(id: "daily", revision: 2, name: "Revised")])
        _ = try PlanImporter.apply(data: data, state: &state)
        XCTAssertEqual(state.recipes.first?.imageID, "photo"); XCTAssertEqual(state.tasks, [completed])
        XCTAssertEqual(state.lots, before.lots); XCTAssertEqual(state.transactions, before.transactions)
        XCTAssertEqual(state.receipts, before.receipts); XCTAssertEqual(state.settings, before.settings); XCTAssertEqual(state.images, before.images)
        XCTAssertTrue(try PlanImporter.apply(data: data, state: &state).isDuplicate)
    }
    func testForgedCompletionAndCyclesRejectAtomically() throws {
        var state = StoreState()
        let fake = PreparationTask(id: "fake", planID: "plan", title: "Fake", date: "2026-12-01", time: "08:00", completed: true)
        XCTAssertThrowsError(try PlanImporter.apply(data: document(reader: 1, recipes: [.init(id: "daily", name: "Daily")], tasks: [fake]), state: &state))
        let cycle = Recipe(id: "daily", name: "Cycle", batchInputs: [.init(id: "self", recipeID: "daily", portions: 1)])
        XCTAssertThrowsError(try PlanImporter.apply(data: document(recipes: [cycle]), state: &state))
        XCTAssertEqual(state, StoreState())
    }
    func testLegacyPayloadAndFingerprintRemainStable() throws {
        var state = StoreState()
        let data = try document(reader: 1, recipes: [.init(id: "daily", name: "Daily")])
        _ = try PlanImporter.apply(data: data, state: &state)
        XCTAssertEqual(state.schemaVersion, 1)
        state = try DocumentExporter.restore(data: DocumentExporter.backup(state: state))
        XCTAssertTrue(try PlanImporter.apply(data: data, state: &state).isDuplicate)
    }
    func testStructuredTaskAndPortionReferencesRejectWrongMealAndReceipt() throws {
        var state = StoreState()
        let task = PreparationTask(id: "task", planID: "plan", mealID: "meal", title: "Marinate", date: "2026-12-01", time: "08:00", recipeID: "marinade", batchRequirementID: "requirement", portionID: "missing")
        XCTAssertThrowsError(try PlanImporter.apply(data: document(recipes: recipes, tasks: [task], requirements: requirements), state: &state))
        var fake = task; fake.portionID = "portion"; fake.completionOperationID = "missing-receipt"
        XCTAssertThrowsError(try PlanImporter.apply(data: document(recipes: recipes, tasks: [fake], requirements: requirements), state: &state))
        XCTAssertEqual(state, StoreState())
    }
    func testPortableRecipesRetainBatchInputsWithoutPrivateRequirementLinks() throws {
        var state = StoreState()
        _ = try PlanImporter.apply(data: document(recipes: recipes, requirements: requirements), state: &state)
        let data = try DocumentExporter.recipes(state: state)
        let exported = try CoreJSON.decoder().decode(DocumentEnvelope.self, from: data)
        XCTAssertEqual(exported.compatibility.minimumReaderVersion, 2)
        XCTAssertNil(exported.payload.recipes.first(where: { $0.id == "daily" })?.batchInputs?.first?.requirementID)
        var destination = StoreState(); _ = try PlanImporter.apply(data: data, state: &destination)
        XCTAssertEqual(destination.recipes.count, 2); XCTAssertTrue(destination.lots.isEmpty)
    }
    func testSyntheticWorkflowExampleValidatesWithoutActualInventory() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("examples/workflows/marinade-plan.json"))
        var state = StoreState(); _ = try PlanImporter.apply(data: data, state: &state)
        XCTAssertEqual(state.batchRequirements.first?.portions?.count, 1)
        XCTAssertTrue(state.batches.isEmpty); XCTAssertTrue(state.receipts.isEmpty)
    }
    func testCompletionCannotBorrowAnUnrelatedPurchaseReceipt() throws {
        var state = StoreState(); state.ingredients = [.init(id: "food", name: "Food")]
        try InventoryEngine.purchase(state: &state, lot: .init(id: "lot", ingredientID: "food", originalQuantity: 10, remainingQuantity: 10, confidence: .exact), operationID: "purchase")
        state.tasks = [.init(id: "task", title: "Claimed done", date: "2026-12-01", time: "08:00", completed: true, completionOperationID: "purchase")]
        XCTAssertThrowsError(try PlanImporter.validateState(state))
    }
    func testNutritionReferencesAndMeasuredStockRejectInvalidEvidence() throws {
        var state = StoreState(); state.ingredients = [.init(id: "food", name: "Food")]
        let noSource = RecipeIngredient(id: "line", ingredientID: "food", quantity: 10, nutritionReference: .init(values: .init(protein: 1), source: " "))
        XCTAssertThrowsError(try PlanImporter.apply(data: document(recipes: [.init(id: "daily", name: "Daily", ingredients: [noSource])]), state: &state))
        let negativeStock = RecipeIngredient(id: "line", ingredientID: "food", quantity: 10, requiresStockMeasurement: true, stockQuantity: -1)
        XCTAssertThrowsError(try PlanImporter.apply(data: document(recipes: [.init(id: "daily", name: "Daily", ingredients: [negativeStock])]), state: &state))
        XCTAssertTrue(state.plans.isEmpty); XCTAssertTrue(state.lots.isEmpty)
    }
    func testRequirementCanLinkPreservedLegacyCompletionWithoutRewritingIt() throws {
        var state = StoreState()
        _ = try PlanImporter.apply(data: document(reader: 1, recipes: [.init(id: "daily", name: "Daily")]), state: &state)
        let legacy = PreparationTask(id: "legacy", planID: "plan", title: "Earlier preparation marker", date: "2026-12-01", time: "08:00", completed: true)
        state.tasks = [legacy]
        var changed = recipes; changed[1].revision = 2
        var linked = requirements; linked[0].preparationTaskID = legacy.id
        _ = try PlanImporter.apply(data: document(revision: 2, recipes: changed, requirements: linked), state: &state)
        XCTAssertEqual(state.tasks, [legacy]); XCTAssertEqual(state.batchRequirements.first?.preparationTaskID, legacy.id)
        XCTAssertTrue(state.batches.isEmpty); XCTAssertTrue(state.transactions.isEmpty)
    }
}
