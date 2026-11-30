import XCTest
import SwiftData
import OpenMealCore
@testable import openMeal

@MainActor final class WorkflowPersistenceTests: XCTestCase {
    func testLegacyCompletedTaskLoadsWithoutCreatingPreparationAndUndoPersists() throws {
        let container = try AppStore.container(inMemory: true)
        var old = StoreState()
        old.tasks = [.init(id: "legacy", title: "Old preparation", date: "2026-11-29", time: "18:00", completed: true)]
        try PlanImporter.validateState(old)
        let context = ModelContext(container)
        let record = Snapshot(payload: try CoreJSON.encoder().encode(old))
        context.insert(record); try context.save()
        let store = try AppStore(container: container)
        XCTAssertEqual(store.state, old)
        XCTAssertTrue(store.state.batches.isEmpty)
        XCTAssertEqual(record.generation, 1)
        try store.transaction { try PreparationTasks.undo(state: &$0, taskID: "legacy", reversalID: "undo-old") }
        let relaunched = try AppStore(container: container)
        XCTAssertFalse(try XCTUnwrap(relaunched.state.tasks.first).completed)
        XCTAssertTrue(relaunched.state.batches.isEmpty)
        XCTAssertTrue(relaunched.state.transactions.allSatisfy { $0.quantity == 0 })
    }
    func testPortionAndTaskReferencesSurviveRelaunch() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        try store.transaction { state in
            state.plans = [.init(id: "plan", name: "Synthetic workflow", startDate: "2026-12-01", endDate: "2026-12-01")]
            state.recipes = [.init(id: "raw", name: "Marinade", servings: 1, stage: .rawMarinated), .init(id: "daily", name: "Cooked meal", batchInputs: [.init(recipeID: "raw", portions: 1, requirementID: "requirement")])]
            state.meals = [.init(id: "meal", planID: "plan", recipeID: "daily", name: "Synthetic meal", date: "2026-12-01", time: "20:00", portionIDs: ["portion"])]
            state.batchRequirements = [.init(id: "requirement", recipeID: "raw", servings: 1, mealIDs: ["meal"], portions: [.init(id: "portion", mealID: "meal", rawProteinGrams: 180, storage: "Freezer")], preparationTaskID: "task")]
            state.tasks = [.init(id: "task", planID: "plan", title: "Marinate", kind: "marinate", date: "2026-12-01", time: "18:00", recipeID: "raw", batchRequirementID: "requirement")]
            state.batches = [.init(id: "batch", name: "Raw portion", recipeSnapshot: state.recipes[0], actualIngredients: [], stage: .rawMarinated, portionID: "portion", assignedMealID: "meal", rawProteinGrams: 180)]
            try PlanImporter.validateState(state)
        }
        let reopened = try AppStore(container: container)
        XCTAssertEqual(reopened.state, store.state)
        XCTAssertEqual(reopened.state.schemaVersion, 2)
        try PlanImporter.validateState(reopened.state)
        XCTAssertEqual(reopened.state.batches.first?.effectiveStage, .rawMarinated)
        XCTAssertEqual(reopened.state.batchRequirements.first?.portions?.first?.id, "portion")
        XCTAssertEqual(reopened.state.tasks.first?.batchRequirementID, "requirement")
    }
    func testRawDefrostShowsRecordedStockLocationsAndNeverAssumesWholeLotTransfer() throws {
        var state = StoreState()
        state.ingredients = [.init(id: "fish", name: "Fish"), .init(id: "salt", name: "Salt")]
        let recipe = Recipe(name: "Fish dish", ingredients: [.init(ingredientID: "fish", quantity: 250), .init(ingredientID: "salt", quantity: 2)])
        let task = PreparationTask(title: "Defrost fish", kind: "defrost", date: "2026-12-01", time: "08:00", quantity: 250, unit: .g)
        state.lots = [.init(id: "fridge-1", ingredientID: "fish", remainingQuantity: 300, confidence: .exact, storage: "Fridge"), .init(id: "fridge-2", ingredientID: "fish", remainingQuantity: 200, confidence: .estimated, storage: "Fridge"), .init(id: "frozen", ingredientID: "fish", remainingQuantity: 250, confidence: .exact, storage: "Freezer"), .init(id: "salt", ingredientID: "salt", remainingQuantity: 50, confidence: .exact)]
        state.recipes = [recipe]; state.tasks = [task]
        try PlanImporter.validateState(state)
        let before = state
        let groups = PreparationStockLocation.groups(task: task, recipe: recipe, servings: 1, state: state)
        XCTAssertEqual(groups.map(\.storage), ["Freezer", "Fridge"])
        XCTAssertEqual(groups.map { $0.ingredient.id }, ["fish", "fish"])
        let fridge = InventoryStock.summary(for: state.ingredients[0], lots: groups[1].lots)
        XCTAssertEqual(fridge.knownQuantity, 500)
        XCTAssertTrue(fridge.hasEstimatedQuantity)
        XCTAssertEqual(state, before)
    }
    func testRecipeIngredientChangeClearsIngredientSpecificNutritionAndStockMetadata() throws {
        let reference = NutritionReference(values: .init(calories: 60, protein: 4), source: "Synthetic curd label", kind: .productLabel)
        let existing = RecipeIngredient(id: "line", ingredientID: "curd", quantity: 30, lotID: "curd-lot", nutritionReference: reference, requiresStockMeasurement: true, stockQuantity: 40)
        let changed = try RecipeLineDraft.make(existing: existing, ingredientID: "oil", quantity: "5", unit: .g, basis: .asSold, optional: false, preparation: "For pan")
        XCTAssertEqual(changed.id, existing.id)
        XCTAssertEqual(changed.ingredientID, "oil")
        XCTAssertEqual(changed.quantity, 5)
        XCTAssertNil(changed.nutritionReference)
        XCTAssertNil(changed.requiresStockMeasurement)
        XCTAssertNil(changed.stockQuantity)
        XCTAssertNil(changed.lotID)
        let same = try RecipeLineDraft.make(existing: existing, ingredientID: "curd", quantity: "35", unit: .g, basis: .raw, optional: false, preparation: "Mix")
        XCTAssertEqual(same.nutritionReference, reference)
        XCTAssertEqual(same.requiresStockMeasurement, true)
        XCTAssertEqual(same.stockQuantity, 40)
        XCTAssertEqual(same.lotID, "curd-lot")
        XCTAssertEqual(same.quantity, 35)
    }
    func testSecondaryCookingDoesNotRelinkCompletedPreparationTask() throws {
        var state = StoreState()
        state.plans = [.init(id: "plan", name: "Synthetic plan", startDate: "2026-12-01", endDate: "2026-12-01")]
        state.recipes = [.init(id: "daily", name: "Synthetic meal")]
        state.meals = [.init(id: "meal", planID: "plan", recipeID: "daily", name: "Synthetic meal", date: "2026-12-01", time: "12:00")]
        state.tasks = [.init(id: "prepared", mealID: "meal", title: "Cook", date: "2026-12-01", time: "12:00", completed: true), .init(id: "defrost", mealID: "meal", title: "Defrost", kind: "defrost", date: "2026-12-01", time: "08:00")]
        try PlanImporter.validateState(state)
        XCTAssertNil(CookingDraft.preparationTaskID(explicit: nil, requirementID: nil, mealID: "meal", state: state))
        XCTAssertEqual(CookingDraft.preparationTaskID(explicit: "prepared", requirementID: nil, mealID: "meal", state: state), "prepared")
        state.tasks[0].completed = false
        XCTAssertEqual(CookingDraft.preparationTaskID(explicit: nil, requirementID: nil, mealID: "meal", state: state), "prepared")
    }
    func testMealDuplicationRequiresNewDatedPortionAllocations() {
        let meal = ScheduledMeal(planID: "plan", recipeID: "daily", name: "Meal", date: "2026-12-01", time: "12:00")
        let ordinary = Recipe(id: "daily", name: "Meal")
        XCTAssertTrue(MealDuplicationDraft.isAllowed(meal: meal, recipe: ordinary))
        var named = meal; named.portionIDs = ["allocated-portion"]
        XCTAssertFalse(MealDuplicationDraft.isAllowed(meal: named, recipe: ordinary))
        let dated = Recipe(id: "daily", name: "Meal", batchInputs: [.init(recipeID: "raw", portions: 1, requirementID: "dated-requirement")])
        XCTAssertFalse(MealDuplicationDraft.isAllowed(meal: meal, recipe: dated))
    }
    func testDurationsUseMinutesAndRemainingSeconds() {
        XCTAssertEqual(Format.duration(1080), "18 min")
        XCTAssertEqual(Format.duration(1200), "20 min")
        XCTAssertEqual(Format.duration(1081), "18 min 1 sec")
        XCTAssertEqual(Format.duration(59), "59 sec")
    }
}
