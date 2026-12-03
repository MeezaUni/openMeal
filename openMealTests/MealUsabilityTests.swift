import XCTest
import OpenMealCore
@testable import openMeal

@MainActor final class MealUsabilityTests: XCTestCase {
    func testReadyChoiceExcludesRawEmptyWrongRecipeAndOtherMealAllocation() {
        let recipe = Recipe(id: "eggs", name: "Eggs")
        let meal = ScheduledMeal(id: "meal", planID: "plan", recipeID: recipe.id, name: recipe.name, date: "2026-12-02", time: "08:30", batchID: "raw")
        var state = StoreState(); state.meals = [meal]
        let ready = PreparedBatch(id: "ready", name: "Ready", recipeSnapshot: recipe, actualIngredients: [])
        var raw = ready; raw.id = "raw"; raw.stage = .rawMarinated
        var empty = ready; empty.id = "empty"; empty.remainingPortions = 0
        var wrong = ready; wrong.id = "wrong"; wrong.recipeSnapshot = Recipe(id: "chicken", name: "Chicken")
        var allocated = ready; allocated.id = "allocated"; allocated.assignedMealID = "other"
        state.batches = [raw, empty, wrong, allocated, ready]
        let original = state
        XCTAssertEqual(MealActionAvailability.readyBatches(for: meal, state: state).map(\.id), ["ready"])
        XCTAssertEqual(state, original, "Opening the meal and choosing a date are read only")
    }

    func testPrimaryReadyContainerIsPreferredAndPartlyEatenMealKeepsLeftovers() {
        let recipe = Recipe(id: "eggs", name: "Eggs")
        let meal = ScheduledMeal(id: "meal", planID: "plan", recipeID: recipe.id, name: recipe.name, date: "2026-12-02", time: "08:30", status: .partiallyConsumed, batchID: "primary")
        var state = StoreState(); state.meals = [meal]
        let primary = PreparedBatch(id: "primary", name: "Primary", recipeSnapshot: recipe, actualIngredients: [], remainingPortions: Decimal(string: "0.5")!)
        var alternate = primary; alternate.id = "alternate"
        state.batches = [alternate, primary]
        XCTAssertEqual(MealActionAvailability.readyBatches(for: meal, state: state).map(\.id), ["primary", "alternate"])
        XCTAssertEqual(MealActionAvailability.statusLabel(for: meal, state: state), "Partly eaten")
        var eaten = meal; eaten.status = .consumed
        XCTAssertTrue(MealActionAvailability.readyBatches(for: eaten, state: state).isEmpty)
        var skipped = meal; skipped.status = .skipped
        XCTAssertTrue(MealActionAvailability.readyBatches(for: skipped, state: state).isEmpty)
    }

    func testPlannedMealWithReadyMatchingFoodShowsReadyToEat() {
        let recipe = Recipe(id: "eggs", name: "Eggs")
        let meal = ScheduledMeal(planID: "plan", recipeID: recipe.id, name: recipe.name, date: "2026-12-02", time: "08:30")
        var state = StoreState()
        XCTAssertEqual(MealActionAvailability.statusLabel(for: meal, state: state), "Planned")
        state.batches = [.init(name: "Ready", recipeSnapshot: recipe, actualIngredients: [])]
        XCTAssertEqual(MealActionAvailability.statusLabel(for: meal, state: state), "Ready to eat")
    }
}
