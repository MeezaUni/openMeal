import XCTest
import SwiftData
import OpenMealCore
@testable import openMeal

@MainActor final class EverydayMealConsumptionTests: XCTestCase {
    func testFriendlyDaysAndCalendarArithmeticRespectZoneAndDST() throws {
        let now = try DateRules.instant(date: "2026-11-02", time: "00:30", timeZone: "America/New_York")
        XCTAssertTrue(FriendlyFormat.dayLabel("2026-11-02", zone: "America/New_York", relativeTo: now).hasPrefix("Today"))
        XCTAssertTrue(FriendlyFormat.dayLabel("2026-11-01", zone: "America/New_York", relativeTo: now).hasPrefix("Yesterday"))
        let yesterday = FriendlyFormat.shifting(now, days: -1, zone: "America/New_York")
        XCTAssertEqual(Format.date(yesterday, zone: "America/New_York"), "2026-11-01")
        XCTAssertEqual(FriendlyFormat.dayLabel("invalid", zone: "UTC", relativeTo: now), "invalid")
    }

    func testCompactNutritionKeepsEstimatedPartialAndUnknownMeaning() {
        let partial = NutritionEstimate(knownValues: .init(calories: 300), referenceKinds: [.genericEstimate])
        let text = FriendlyFormat.nutrition(partial)
        XCTAssertTrue(text.contains("Estimated"))
        XCTAssertTrue(text.contains("partial"))
        XCTAssertTrue(text.contains("300 kcal"))
        XCTAssertTrue(text.contains("Protein unknown"))
        XCTAssertFalse(text.contains("0 g"))
        let complete = NutritionEstimate(values: .init(calories: 420, protein: 30, carbohydrates: 40, fat: 12))
        XCTAssertFalse(FriendlyFormat.nutrition(complete).contains("partial"))
    }

    func testPartialMealDefaultsToOutstandingAndOneReadyStockDebitSurvivesRelaunch() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        try store.transaction { $0 = try fixture() }
        let date = try DateRules.instant(date: "2026-12-02", time: "12:00", timeZone: "Asia/Kolkata")
        let lots = store.state.lots
        XCTAssertEqual(NativeMealConsumptionDraft.defaultPortions(state: store.state, batchID: "ready", mealID: "meal"), 2)
        try store.transaction { try NativeMealConsumptionDraft.save(state: &$0, batchID: "ready", mealID: "meal", amount: "0.5", date: date, timeZone: "Asia/Kolkata", operationID: "eat-half") }
        XCTAssertEqual(NativeMealConsumptionDraft.defaultPortions(state: store.state, batchID: "ready", mealID: "meal"), Decimal(string: "1.5"))
        let after = store.state
        try store.transaction { try NativeMealConsumptionDraft.save(state: &$0, batchID: "ready", mealID: "meal", amount: "0.5", date: date, timeZone: "Asia/Kolkata", operationID: "eat-half") }
        XCTAssertEqual(store.state, after)
        let reopened = try AppStore(container: container)
        XCTAssertEqual(reopened.state.lots, lots)
        XCTAssertEqual(reopened.state.batches.first?.remainingPortions, Decimal(string: "2.5"))
        XCTAssertEqual(reopened.state.consumptions.count, 1)
        XCTAssertEqual(reopened.state.consumptions[0].effectiveDate(timeZone: "UTC"), "2026-12-02")
        XCTAssertEqual(reopened.state.transactions.filter { $0.kind == .consumption }.count, 1)
        XCTAssertEqual(reopened.state.meals[0].status, .partiallyConsumed)
    }

    func testDefaultsUseSmallerAvailableAmountAndNoMealRequiresReviewedAmount() throws {
        var state = try fixture()
        state.batches[0].remainingPortions = Decimal(string: "0.25")!
        XCTAssertEqual(NativeMealConsumptionDraft.defaultPortions(state: state, batchID: "ready", mealID: "meal"), Decimal(string: "0.25"))
        XCTAssertNil(NativeMealConsumptionDraft.defaultPortions(state: state, batchID: "ready", mealID: nil))
        let before = state
        XCTAssertThrowsError(try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: nil, amount: "", date: .now, timeZone: "Asia/Kolkata", operationID: "empty"))
        XCTAssertEqual(state, before)
    }

    func testRawFoodFullMealAndOversizedMealAreRejectedWithoutMutation() throws {
        var state = try fixture()
        let before = state
        XCTAssertThrowsError(try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "3", date: .now, timeZone: "Asia/Kolkata", operationID: "too-much"))
        XCTAssertEqual(state, before)
        state.batches[0].stage = .rawMarinated
        XCTAssertNil(NativeMealConsumptionDraft.defaultPortions(state: state, batchID: "ready", mealID: "meal"))
        let raw = state
        XCTAssertThrowsError(try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "1", date: .now, timeZone: "Asia/Kolkata", operationID: "raw"))
        XCTAssertEqual(state, raw)
        state = before
        state.consumptions = [.init(operationID: "prior", name: "Meal", mealID: "meal", batchID: "ready", portions: 2, nutrition: .init())]
        XCTAssertNil(NativeMealConsumptionDraft.defaultPortions(state: state, batchID: "ready", mealID: "meal"))
        let full = state
        XCTAssertThrowsError(try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "1", date: .now, timeZone: "Asia/Kolkata", operationID: "full"))
        XCTAssertEqual(state, full)
    }

    func testOpeningDraftAndFailedSavePreservePersistentState() throws {
        let container = try AppStore.container(inMemory: true)
        let initial = try AppStore(container: container)
        try initial.transaction { $0 = try fixture() }
        let store = try AppStore(container: container, saveContext: { _ in throw DomainError("Simulated save failure") })
        let before = store.state
        _ = NativeMealConsumptionDraft.defaultPortions(state: store.state, batchID: "ready", mealID: "meal")
        XCTAssertEqual(store.state, before)
        XCTAssertThrowsError(try store.transaction { try NativeMealConsumptionDraft.save(state: &$0, batchID: "ready", mealID: "meal", amount: "0.5", date: .now, timeZone: "Asia/Kolkata", operationID: "failure") })
        XCTAssertEqual(store.state, before)
        XCTAssertEqual(try AppStore(container: container).state, before)
    }

    func testWeighedMealUsesExactRecordedWeightAndKeepsRawStockUntouched() throws {
        var state = try fixture()
        state.batches[0].preparedQuantity = 300; state.batches[0].remainingQuantity = 300
        let lots = state.lots
        let date = try DateRules.instant(date: "2026-12-02", time: "12:00", timeZone: "Asia/Kolkata")
        try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "25", date: date, timeZone: "Asia/Kolkata", operationID: "weighed", byWeight: true)
        XCTAssertEqual(state.lots, lots)
        XCTAssertEqual(state.batches[0].remainingQuantity, 275)
        XCTAssertEqual(state.batches[0].remainingPortions, Decimal(string: "2.75"))
        XCTAssertEqual(state.consumptions[0].quantity, 25)
        XCTAssertEqual(state.consumptions[0].portions, Decimal(string: "0.25"))
        XCTAssertEqual(state.transactions.filter { $0.kind == .consumption }.count, 1)
        let after = state
        try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "25", date: date, timeZone: "Asia/Kolkata", operationID: "weighed", byWeight: true)
        XCTAssertEqual(state, after)
        XCTAssertThrowsError(try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "200", date: date, timeZone: "Asia/Kolkata", operationID: "over-meal", byWeight: true))
        XCTAssertEqual(state, after)
    }

    func testUnlinkedMealAssignmentAndEatingAreOneExplicitAtomicSave() throws {
        var state = try fixture()
        state.meals[0].batchID = nil; state.meals[0].status = .planned
        let before = state
        XCTAssertEqual(NativeMealConsumptionDraft.defaultPortions(state: state, batchID: "ready", mealID: "meal"), 2)
        XCTAssertEqual(state, before)
        XCTAssertThrowsError(try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "3", date: .now, timeZone: "Asia/Kolkata", operationID: "invalid"))
        XCTAssertEqual(state, before)
        try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "1", date: .now, timeZone: "Asia/Kolkata", operationID: "assign-eat")
        XCTAssertEqual(state.meals[0].batchID, "ready")
        XCTAssertEqual(state.meals[0].status, .partiallyConsumed)
        XCTAssertEqual(state.lots, before.lots)
        XCTAssertEqual(state.consumptions.count, 1)
    }

    func testLastWeighedRemainderCanBeFinishedWithoutRoundingOverdraw() throws {
        var state = try fixture()
        state.batches[0].originalPortions = 1
        state.batches[0].remainingPortions = 1 / Decimal(3)
        state.batches[0].preparedQuantity = 300
        state.batches[0].remainingQuantity = 100
        let lots = state.lots
        try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: nil, amount: "100", date: .now, timeZone: "Asia/Kolkata", operationID: "finish-weight", byWeight: true)
        XCTAssertEqual(state.lots, lots)
        XCTAssertEqual(state.batches[0].remainingPortions, 0)
        XCTAssertEqual(state.batches[0].remainingQuantity, 0)
        XCTAssertEqual(state.consumptions[0].quantity, 100)
    }

    func testExplicitExtraServingRecordsActualIntakeWithinAvailableFood() throws {
        var state = try fixture()
        let lots = state.lots
        let before = state
        XCTAssertThrowsError(try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "4", date: .now, timeZone: "Asia/Kolkata", operationID: "over-stock", allowExtra: true))
        XCTAssertEqual(state, before)
        try NativeMealConsumptionDraft.save(state: &state, batchID: "ready", mealID: "meal", amount: "3", date: .now, timeZone: "Asia/Kolkata", operationID: "actual-extra", allowExtra: true)
        XCTAssertEqual(state.lots, lots)
        XCTAssertEqual(state.consumptions[0].portions, 3)
        XCTAssertEqual(state.meals[0].status, .consumed)
        XCTAssertEqual(state.batches[0].remainingPortions, 0)
    }

    private func fixture() throws -> StoreState {
        var state = StoreState()
        state.ingredients = [.init(id: "rice", name: "Rice", nutrition: .init(calories: 100, protein: 10, carbohydrates: 10, fat: 1), source: "Synthetic reference for persistence tests")]
        state.lots = [.init(id: "rice-lot", ingredientID: "rice", remainingQuantity: 500, confidence: .exact)]
        let line = RecipeIngredient(ingredientID: "rice", quantity: 100)
        let recipe = Recipe(id: "recipe", name: "Ready meal", servings: 3, ingredients: [line])
        state.recipes = [recipe]
        state.plans = [.init(id: "plan", name: "Plan", startDate: "2026-12-02", endDate: "2026-12-02")]
        state.meals = [.init(id: "meal", planID: "plan", recipeID: "recipe", name: "Meal", date: "2026-12-02", time: "12:00", servings: 2)]
        try InventoryEngine.prepare(state: &state, batch: .init(id: "ready", name: "Ready meal", recipeSnapshot: recipe, actualIngredients: [line], originalPortions: 3, remainingPortions: 3, mealID: "meal"), operationID: "cook")
        return state
    }
}
