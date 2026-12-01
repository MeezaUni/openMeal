import XCTest
@testable import OpenMealCore
final class StorageConfirmationTests: XCTestCase {
    func testUnconfirmedSeafoodStorageRequiresConfirmationBeforeDefrostOrCooking() throws {
        var state = StoreState()
        state.ingredients = [.init(id: "prawn", name: "Prawn")]
        let recipe = Recipe(id: "recipe", name: "Prawns", ingredients: [.init(ingredientID: "prawn", quantity: 200)])
        state.recipes = [recipe]
        state.lots = [.init(id: "lot", ingredientID: "prawn", remainingQuantity: 400, confidence: .exact, storage: "Unconfirmed — inspect storage")]
        state.tasks = [.init(id: "thaw", title: "Check prawns", kind: "defrost", date: "2026-12-01", time: "08:00", timeZone: "Asia/Kolkata", recipeID: "recipe")]
        let before = state
        XCTAssertThrowsError(try PreparationTasks.complete(state: &state, taskID: "thaw", operationID: "check"))
        let batch = PreparedBatch(id: "cook", name: "Prawns", recipeSnapshot: recipe, actualIngredients: recipe.ingredients)
        XCTAssertThrowsError(try InventoryEngine.prepare(state: &state, batch: batch, operationID: "cook"))
        XCTAssertEqual(state, before)
        try InventoryEngine.transfer(state: &state, lotID: "lot", batchID: nil, storage: "Refrigerator", operationID: "confirmed-storage")
        try PreparationTasks.complete(state: &state, taskID: "thaw", operationID: "check")
        XCTAssertEqual(state.lots[0].remainingQuantity, 400); XCTAssertTrue(state.consumptions.isEmpty)
        try InventoryEngine.prepare(state: &state, batch: batch, operationID: "cook")
        XCTAssertEqual(state.lots[0].remainingQuantity, 200); XCTAssertTrue(state.consumptions.isEmpty)
    }
}
