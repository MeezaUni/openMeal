import Foundation
import XCTest
@testable import OpenMealCore

final class PreparationWorkflowTests: XCTestCase {
    func testRawMarinatedBatchCannotBeEatenAndCookingCarriesItsNutrition() throws {
        let chicken = IngredientDefinition(id: "chicken", name: "Chicken", nutrition: .init(calories: 100, protein: 20, carbohydrates: 0, fat: 2), source: "Synthetic test reference")
        let marinade = Recipe(id: "marinade", name: "Marinade", servings: 2, ingredients: [.init(ingredientID: "chicken", quantity: 360)], stage: .rawMarinated)
        let dinner = Recipe(id: "dinner", name: "Dinner", ingredients: [], batchInputs: [.init(id: "protein", recipeID: "marinade", portions: 1)])
        var state = StoreState(); state.ingredients = [chicken]; state.recipes = [marinade,dinner]
        state.lots = [.init(id: "lot", ingredientID: "chicken", originalQuantity: 360, remainingQuantity: 360, confidence: .exact)]
        let raw = PreparedBatch(id: "raw", name: "Raw chicken", recipeSnapshot: marinade, actualIngredients: marinade.ingredients, originalPortions: 2, remainingPortions: 2, stage: .rawMarinated)
        try InventoryEngine.prepare(state: &state, batch: raw, operationID: "marinate")
        XCTAssertEqual(state.lots[0].remainingQuantity, 0)
        let before = state
        XCTAssertThrowsError(try InventoryEngine.consume(state: &state, batchID: "raw", portions: 1, mealID: nil, operationID: "unsafe"))
        XCTAssertEqual(state,before)
        let cooked = PreparedBatch(id: "cooked", name: "Dinner", recipeSnapshot: dinner, actualIngredients: [], batchInputs: [.init(batchID: "raw", portions: 1)])
        try InventoryEngine.prepare(state: &state, batch: cooked, operationID: "cook")
        XCTAssertEqual(state.batches.first { $0.id == "raw" }?.remainingPortions, 1)
        XCTAssertEqual(state.batches.first { $0.id == "cooked" }?.nutrition.values.calories, 180)
        XCTAssertTrue(state.consumptions.isEmpty)
        let once = state; try InventoryEngine.prepare(state: &state, batch: cooked, operationID: "cook"); XCTAssertEqual(state,once)
        XCTAssertThrowsError(try InventoryEngine.reverse(state: &state, operationID: "marinate", reversalID: "too-early"))
        try InventoryEngine.consume(state: &state, batchID: "cooked", portions: Decimal(string: "0.5")!, mealID: nil, operationID: "eat")
        XCTAssertEqual(state.consumptions[0].nutrition.values.calories, 90)
        XCTAssertEqual(state.lots[0].remainingQuantity, 0)
    }
    func testTaskCompletionIsExplicitReversibleAndOrdered() throws {
        var state = StoreState()
        state.tasks = [.init(id: "later", title: "Later", date: "2026-12-02", time: "10:00"),.init(id: "early", title: "Early", date: "2026-12-01", time: "10:00")]
        XCTAssertEqual(PreparationTasks.ordered(state.tasks).map(\.id), ["early","later"])
        try PreparationTasks.complete(state: &state, taskID: "early", operationID: "complete")
        XCTAssertTrue(state.tasks[1].completed); XCTAssertEqual(state.tasks[1].completionOperationID,"complete")
        let once=state; try PreparationTasks.complete(state: &state,taskID: "early", operationID: "complete"); XCTAssertEqual(state,once)
        try PreparationTasks.undo(state: &state,taskID: "early",reversalID: "undo")
        let undone = state
        try PreparationTasks.undo(state: &state,taskID: "early",reversalID: "undo"); XCTAssertEqual(state,undone)
        XCTAssertFalse(state.tasks.first { $0.id == "early" }!.completed)
        XCTAssertTrue(state.transactions.allSatisfy { $0.quantity == 0 })
    }
    func testNamedRawPortionsMeasuredWeightsAndTaskUndoAreAtomic() throws {
        let food = IngredientDefinition(id: "food", name: "Chicken", nutrition: .init(calories: 100, protein: 20, carbohydrates: 0, fat: 2), source: "Synthetic")
        let rawRecipe = Recipe(id: "mar", name: "Marinade", servings: 2, ingredients: [.init(ingredientID: "food", quantity: 360)], stage: .rawMarinated, rawProteinIngredientID: "food")
        let dinner = Recipe(id: "dinner", name: "Dinner", batchInputs: [.init(recipeID: "mar", portions: 1, requirementID: "req")])
        var state = StoreState(); state.ingredients = [food]; state.recipes = [rawRecipe,dinner]
        state.lots = [.init(id: "lot", ingredientID: "food", originalQuantity: 360, remainingQuantity: 360, confidence: .exact)]
        state.plans = [.init(id: "plan", name: "Plan", startDate: "2026-12-01", endDate: "2026-12-02")]
        state.meals = [ScheduledMeal(id: "meal1", planID: "plan", recipeID: "dinner", name: "Dinner", date: "2026-12-01", time: "12:00", portionIDs: ["portion1"]),ScheduledMeal(id: "meal2", planID: "plan", recipeID: "dinner", name: "Dinner", date: "2026-12-02", time: "12:00", portionIDs: ["portion2"])]
        state.tasks = [.init(id: "task", planID: "plan", title: "Marinate", kind: "marinate", date: "2026-11-30", time: "19:00", recipeID: "mar", batchRequirementID: "req")]
        state.batchRequirements = [.init(id: "req", recipeID: "mar", servings: 2, mealIDs: ["meal1","meal2"], portions: [.init(id: "portion1", mealID: "meal1", rawProteinGrams: 180, storage: "Refrigerator"),.init(id: "portion2", mealID: "meal2", rawProteinGrams: 180, storage: "Freezer")])]
        let before = state
        let raw = PreparedBatch(id: "raw", name: "Marinade", recipeSnapshot: rawRecipe, actualIngredients: rawRecipe.ingredients, originalPortions: 2, remainingPortions: 2, requirementID: "req", stage: .rawMarinated, portionRecords: [.init(id: "portion1", measuredWeightGrams: 220, storage: "Refrigerator"),.init(id: "portion2", measuredWeightGrams: 235, storage: "Freezer")], preparationTaskID: "task")
        try InventoryEngine.prepare(state: &state, batch: raw, operationID: "prep")
        XCTAssertEqual(state.batches.count,3); XCTAssertTrue(state.tasks[0].completed)
        let child = state.batches.first { $0.portionID == "portion2" }!
        let beforeSplit = state
        XCTAssertThrowsError(try InventoryEngine.splitBatch(state: &state, batchID: child.id, containerID: "orphan", name: "Orphan", portions: 1, storage: "Freezer", operationID: "split-labelled"))
        XCTAssertEqual(state,beforeSplit)
        XCTAssertEqual(child.preparedQuantity,235); XCTAssertEqual(child.rawProteinGrams,180); XCTAssertEqual(child.nutrition.values.calories,180)
        XCTAssertEqual(state.batches.first { $0.id == "raw" }?.remainingPortions,0)
        let uses = try BatchPlanning.uses(for: dinner, servings: 1, mealID: "meal1", state: state)
        XCTAssertEqual(uses.map(\.batchID),["raw.portion1"])
        try InventoryEngine.prepare(state: &state, batch: .init(id: "cooked", name: "Dinner", recipeSnapshot: dinner, actualIngredients: [], mealID: "meal1", batchInputs: uses), operationID: "cook")
        let afterCooking = state
        XCTAssertThrowsError(try PreparationTasks.undo(state: &state, taskID: "task", reversalID: "unsafe")); XCTAssertEqual(state,afterCooking)
        try InventoryEngine.reverse(state: &state, operationID: "cook", reversalID: "undo-cook")
        try PreparationTasks.undo(state: &state, taskID: "task", reversalID: "undo-prep")
        XCTAssertTrue(state.batches.isEmpty); XCTAssertEqual(state.lots,before.lots)
        XCTAssertEqual(state.tasks,before.tasks); XCTAssertEqual(state.meals.sorted { $0.id < $1.id },before.meals.sorted { $0.id < $1.id })
    }
    func testEdibleYieldRequiresSeparateMeasuredWholeStockDebit() throws {
        let food = IngredientDefinition(id: "lemon", name: "Lemon juice", nutrition: .init(calories: 20, protein: 0, carbohydrates: 5, fat: 0), source: "Synthetic")
        var state = StoreState(); state.ingredients = [food]
        state.lots = [.init(id: "whole", ingredientID: "lemon", originalQuantity: 200, remainingQuantity: 200, confidence: .exact)]
        let planned = RecipeIngredient(ingredientID: "lemon", quantity: 18, requiresStockMeasurement: true)
        let before=state
        XCTAssertThrowsError(try InventoryEngine.prepare(state: &state, batch: .init(name: "Juice", actualIngredients: [planned]), operationID: "missing"))
        XCTAssertEqual(state,before)
        var measured=planned; measured.stockQuantity=60
        try InventoryEngine.prepare(state: &state, batch: .init(id: "yield", name: "Measured juice", actualIngredients: [measured], originalPortions: 2, remainingPortions: 2), operationID: "measured")
        XCTAssertEqual(state.lots[0].remainingQuantity,140)
        XCTAssertEqual(state.batches[0].nutrition.values.calories,Decimal(string: "3.6"))
        try InventoryEngine.splitBatch(state: &state,batchID: "yield", containerID: "half",name: "Half",portions: 1,storage: "Refrigerator",operationID: "split")
        XCTAssertEqual(state.batches.first { $0.id == "half" }?.actualIngredients[0].stockQuantity,30)
    }
    func testDefrostTransfersOnlyAndUndoRestoresStorageAndTask() throws {
        var state = StoreState()
        let recipe=Recipe(id: "raw-recipe",name: "Raw",ingredients: [.init(ingredientID: "food",quantity: 180)],stage: .rawMarinated)
        state.ingredients = [.init(id: "food",name: "Food")]; state.recipes=[recipe]
        state.batches = [.init(id: "portion",name: "Raw portion",recipeSnapshot: recipe,actualIngredients: recipe.ingredients,storage: "Freezer",stage: .rawMarinated,portionID: "p")]
        state.tasks = [.init(id: "thaw",title: "Defrost named portion",kind: "Defrost",date: "2000-01-01",time: "21:00",portionID: "p",toStorage: "Refrigerator")]
        let before=state
        try PreparationTasks.complete(state: &state,taskID: "thaw",operationID: "transfer")
        XCTAssertEqual(state.batches[0].storage,"Refrigerator"); XCTAssertEqual(state.batches[0].remainingPortions,1)
        XCTAssertEqual(state.batches[0].defrostedDate,PreparationTasks.localDate(.now,zone: state.settings.timeZone))
        XCTAssertTrue(state.consumptions.isEmpty); XCTAssertTrue(state.transactions.allSatisfy { $0.quantity == 0 })
        try PreparationTasks.undo(state: &state,taskID: "thaw",reversalID: "undo")
        XCTAssertEqual(state.batches,before.batches); XCTAssertEqual(state.tasks,before.tasks)
    }

    func testPartialRawPortionCanBeCookedInTwoConfirmationsForOneMeal() throws {
        var state=StoreState()
        state.ingredients=[.init(id: "food",name: "Food",nutrition: .init(calories: 100),source: "Synthetic")]
        let raw=Recipe(id: "raw-recipe",name: "Raw",ingredients: [.init(ingredientID: "food",quantity: 180)],stage: .rawMarinated)
        let cooked=Recipe(id: "cooked-recipe",name: "Cooked",batchInputs: [.init(recipeID: raw.id,portions: 1)])
        state.recipes=[raw,cooked];state.plans=[.init(id: "plan",name: "Plan",startDate: "2026-12-01",endDate: "2026-12-01")]
        state.meals=[.init(id: "meal",planID: "plan",recipeID: cooked.id,name: "Meal",date: "2026-12-01",time: "12:00")]
        state.batches=[.init(id: "raw",name: "Raw",recipeSnapshot: raw,actualIngredients: raw.ingredients,nutrition: .init(values: .init(calories: 180)),stage: .rawMarinated,assignedMealID: "meal")]
        let half=Decimal(string: "0.5")!
        for id in ["first","second"] {
            let uses=try BatchPlanning.uses(for: cooked,servings: half,mealID: "meal",state: state)
            try InventoryEngine.prepare(state: &state,batch: .init(id: id,name: "Cooked half",recipeSnapshot: cooked,actualIngredients: [],originalPortions: half,remainingPortions: half,mealID: "meal",batchInputs: uses),operationID: id)
        }
        XCTAssertEqual(BatchPlanning.unpreparedServings(for: "meal",state: state),0)
        XCTAssertEqual(state.meals[0].batchID,"first")
        XCTAssertEqual(state.batches.first { $0.id == "raw" }?.remainingPortions,0)
        try InventoryEngine.consume(state: &state,batchID: "first",portions: half,mealID: "meal",operationID: "eat-first")
        try InventoryEngine.consume(state: &state,batchID: "second",portions: half,mealID: "meal",operationID: "eat-second")
        XCTAssertEqual(state.meals[0].status,.consumed)
        XCTAssertEqual(NutritionEngine.combine(state.consumptions.map(\.nutrition)).values.calories,180)
    }

    func testAssignedStandaloneBatchDoesNotPermitAnotherFullPreparation() throws {
        var state=StoreState()
        let recipe=Recipe(id: "recipe",name: "Food",ingredients: [.init(ingredientID: "food",quantity: 100)])
        state.ingredients=[.init(id: "food",name: "Food")];state.recipes=[recipe]
        state.lots=[.init(id: "lot",ingredientID: "food",remainingQuantity: 200,confidence: .exact)]
        state.plans=[.init(id: "plan",name: "Plan",startDate: "2026-12-01",endDate: "2026-12-01")]
        state.meals=[.init(id: "meal",planID: "plan",recipeID: "recipe",name: "Food",date: "2026-12-01",time: "12:00")]
        try InventoryEngine.prepare(state: &state,batch: .init(id: "standalone",name: "Food",recipeSnapshot: recipe,actualIngredients: recipe.ingredients),operationID: "prepare")
        try InventoryEngine.assignBatch(state: &state,batchID: "standalone",mealID: "meal",operationID: "assign")
        XCTAssertEqual(BatchPlanning.unpreparedServings(for: "meal",state: state),0)
        let before=state
        XCTAssertThrowsError(try InventoryEngine.prepare(state: &state,batch: .init(id: "duplicate",name: "Food",recipeSnapshot: recipe,actualIngredients: recipe.ingredients,mealID: "meal"),operationID: "duplicate"))
        XCTAssertEqual(state,before)
    }

    func testAssignedPartialStandaloneLeftoversAllowOnlyTheMissingHalf() throws {
        var state=StoreState()
        let recipe=Recipe(id: "recipe",name: "Food",ingredients: [.init(ingredientID: "food",quantity: 100)])
        state.ingredients=[.init(id: "food",name: "Food")];state.recipes=[recipe]
        state.lots=[.init(id: "lot",ingredientID: "food",remainingQuantity: 200,confidence: .exact)]
        state.plans=[.init(id: "plan",name: "Plan",startDate: "2026-12-01",endDate: "2026-12-01")]
        state.meals=[.init(id: "meal",planID: "plan",recipeID: "recipe",name: "Food",date: "2026-12-01",time: "12:00")]
        let half=Decimal(string: "0.5")!
        try InventoryEngine.prepare(state: &state,batch: .init(id: "standalone",name: "Food",recipeSnapshot: recipe,actualIngredients: recipe.ingredients),operationID: "prepare")
        try InventoryEngine.consume(state: &state,batchID: "standalone",portions: half,mealID: nil,operationID: "unplanned")
        try InventoryEngine.assignBatch(state: &state,batchID: "standalone",mealID: "meal",operationID: "assign")
        XCTAssertEqual(BatchPlanning.unpreparedServings(for: "meal",state: state),half)
        var actual=recipe.ingredients;actual[0].quantity=50
        try InventoryEngine.prepare(state: &state,batch: .init(id: "missing-half",name: "Half",recipeSnapshot: recipe,actualIngredients: actual,originalPortions: half,remainingPortions: half,mealID: "meal"),operationID: "prepare-half")
        XCTAssertEqual(BatchPlanning.unpreparedServings(for: "meal",state: state),0)
        try InventoryEngine.consume(state: &state,batchID: "standalone",portions: half,mealID: "meal",operationID: "planned-first")
        XCTAssertEqual(BatchPlanning.unpreparedServings(for: "meal",state: state),0)
        try InventoryEngine.consume(state: &state,batchID: "missing-half",portions: half,mealID: "meal",operationID: "planned-second")
        XCTAssertEqual(state.meals[0].status,.consumed)
    }

    func testEatingFromAnotherRecipeContainerCountsTowardMealRemainder() throws {
        var state=StoreState();let half=Decimal(string: "0.5")!,quarter=Decimal(string: "0.25")!
        let recipe=Recipe(id: "recipe",name: "Food",ingredients: [.init(ingredientID: "food",quantity: 100)])
        state.ingredients=[.init(id: "food",name: "Food")];state.recipes=[recipe]
        state.plans=[.init(id: "plan",name: "Plan",startDate: "2026-12-01",endDate: "2026-12-01")]
        state.meals=[.init(id: "meal",planID: "plan",recipeID: "recipe",name: "Meal",date: "2026-12-01",time: "12:00",status: .prepared,batchID: "own")]
        state.batches=[.init(id: "own",name: "Own half",recipeSnapshot: recipe,actualIngredients: recipe.ingredients,originalPortions: half,remainingPortions: half,mealID: "meal"),.init(id: "other",name: "Other quarter",recipeSnapshot: recipe,actualIngredients: recipe.ingredients,originalPortions: quarter,remainingPortions: quarter)]
        try InventoryEngine.consume(state: &state,batchID: "own",portions: half,mealID: "meal",operationID: "eat-own")
        try InventoryEngine.consume(state: &state,batchID: "other",portions: quarter,mealID: "meal",operationID: "eat-other")
        XCTAssertEqual(BatchPlanning.unpreparedServings(for: "meal",state: state),quarter)
    }

}
