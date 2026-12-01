import XCTest
@testable import OpenMealCore

final class PlannedNutritionTests: XCTestCase {
    func testAssignedRawNutritionRemainsSavedWhenCurrentMarinadeRecipeChanges() throws {
        var state = StoreState()
        state.ingredients = [.init(id: "food", name: "Food", nutrition: .init(calories: 100, protein: 10, carbohydrates: 2, fat: 3), source: "Synthetic generic reference", nutritionKind: .genericEstimate)]
        let raw = Recipe(id: "raw", name: "Raw", servings: 2, ingredients: [.init(ingredientID: "food", quantity: 200)], stage: .rawMarinated)
        let cooked = Recipe(id: "cook", name: "Cook", ingredients: [.init(ingredientID: "food", quantity: 50)], batchInputs: [.init(id: "input", recipeID: "raw", portions: 1)])
        state.recipes = [raw, cooked]
        let meal = ScheduledMeal(id: "meal", planID: "plan", recipeID: "cook", name: "Meal", date: "2026-12-01", time: "12:00", timeZone: "Asia/Kolkata", type: "Lunch", portionIDs: ["portion"])
        state.meals = [meal]
        state.batches = [.init(id: "portion-stock", name: "Portion", recipeSnapshot: raw, actualIngredients: [], nutrition: .init(values: .init(calories: 90, protein: 9, carbohydrates: 1, fat: 2), referenceKinds: [.genericEstimate]), stage: .rawMarinated, portionID: "portion", assignedMealID: "meal")]
        let before = try NutritionEngine.estimate(meal: meal, state: state)
        state.batches[0].assignedMealID = nil
        XCTAssertEqual(try NutritionEngine.estimate(meal: meal, state: state), before)
        XCTAssertEqual(before.values.calories, 140)
        state.recipes[0].ingredients[0].quantity = 900
        XCTAssertEqual(try NutritionEngine.estimate(meal: meal, state: state), before)
        XCTAssertEqual(try StatisticsEngine.dailyNutrition(state: state, from: "2026-12-01", through: "2026-12-01", timeZone: "Asia/Kolkata")[0].planned.values.calories, 140)
    }
}
