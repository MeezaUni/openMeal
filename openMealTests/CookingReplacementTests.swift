import XCTest
import SwiftData
import OpenMealCore
@testable import openMeal

@MainActor final class CookingReplacementTests: XCTestCase {
    func testSourceOnlyNutritionPreviewRemainsCompleteAndMatchesPreparation() throws {
        var (state, recipe) = nutritionFixture()
        let inputs = [BatchInputUse(batchID: "raw-stock", portions: 1)]
        let before = state
        let preview = try CookingDraft.nutrition(lines: [], inputs: inputs, state: state)
        XCTAssertTrue(preview.hasCompleteMacros)
        XCTAssertEqual(preview.values.calories, 200)
        XCTAssertEqual(preview.values.protein, 20)
        XCTAssertEqual(state, before)
        try InventoryEngine.prepare(state: &state, batch: .init(id: "cooked", name: recipe.name, recipeSnapshot: recipe, actualIngredients: [], batchInputs: inputs), operationID: "source-only")
        XCTAssertEqual(preview, state.batches.last?.nutrition)
    }

    func testFreshAndSourceNutritionPreviewAddsOnlyActualContributions() throws {
        var (state, recipe) = nutritionFixture()
        let inputs = [BatchInputUse(batchID: "raw-stock", portions: 1)]
        let lines = [RecipeIngredient(ingredientID: "milk", quantity: 50, unit: .ml, basis: .asSold)]
        let preview = try CookingDraft.nutrition(lines: lines, inputs: inputs, state: state)
        XCTAssertTrue(preview.hasCompleteMacros)
        XCTAssertEqual(preview.values.calories, 230)
        XCTAssertEqual(preview.values.protein, 22)
        try InventoryEngine.prepare(state: &state, batch: .init(id: "cooked", name: recipe.name, recipeSnapshot: recipe, actualIngredients: lines, batchInputs: inputs), operationID: "fresh-and-source")
        XCTAssertEqual(preview, state.batches.last?.nutrition)
        XCTAssertFalse(try CookingDraft.nutrition(lines: [], inputs: [], state: state).hasCompleteMacros)
        XCTAssertThrowsError(try CookingDraft.nutrition(lines: [], inputs: [.init(batchID: "missing", portions: 1)], state: state))
    }

    private func nutritionFixture() -> (StoreState, Recipe) {
        let raw = Recipe(id: "raw", name: "Synthetic raw stock", stage: .rawMarinated)
        let cooked = Recipe(id: "cooked-recipe", name: "Synthetic cooked meal", batchInputs: [.init(recipeID: "raw", portions: 1)])
        var state = StoreState()
        state.ingredients = [.init(id: "milk", name: "Milk", defaultUnit: .ml, nutrition: .init(calories: 60, protein: 4, carbohydrates: 5, fat: 3), referenceUnit: .ml, basis: .asSold, source: "Synthetic label")]
        state.recipes = [raw, cooked]
        state.lots = [.init(ingredientID: "milk", remainingQuantity: 100, unit: .ml, confidence: .exact)]
        state.batches = [.init(id: "raw-stock", name: raw.name, recipeSnapshot: raw, actualIngredients: [], originalPortions: 2, remainingPortions: 2, nutrition: .init(values: .init(calories: 400, protein: 40, carbohydrates: 20, fat: 10)), stage: .rawMarinated)]
        return (state, cooked)
    }

    func testSessionReplacementUsesFreshMetadataAndPersistsOnlyReplacementStockAndNutrition() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        let original = RecipeIngredient(id: "line", ingredientID: "curd", quantity: 30, unit: .g, optional: true, preparation: "Drain the curd", lotID: "curd-lot", nutritionReference: .init(values: .init(calories: 900, protein: 90), source: "Original label", kind: .productLabel), requiresStockMeasurement: true, stockQuantity: 40, stockDeductionPending: true, stockDeductionReason: "Old juice measurement", quantityConfidence: .estimated)
        var savedLine = original
        savedLine.stockDeductionPending = nil; savedLine.stockDeductionReason = nil
        let recipe = Recipe(id: "recipe", name: "Synthetic session", ingredients: [savedLine])
        let replacement = IngredientDefinition(id: "milk", name: "Milk", defaultUnit: .ml, nutrition: .init(calories: 60, protein: 4, carbohydrates: 5, fat: 3), referenceUnit: .ml, basis: .asSold, source: "Synthetic milk label")
        try store.transaction { state in
            state.ingredients = [.init(id: "curd", name: "Curd"), replacement]
            state.recipes = [recipe]
            state.lots = [.init(id: "curd-lot", ingredientID: "curd", remainingQuantity: 100, confidence: .exact), .init(id: "milk-lot", ingredientID: "milk", remainingQuantity: 500, unit: .ml, confidence: .exact)]
        }
        let before = store.state
        let changed = try CookingDraft.replacement(line: original, with: replacement, quantity: "50", unit: .ml, recipe: recipe)
        XCTAssertEqual(store.state, before, "Editing a session draft must not write inventory or the recipe")
        XCTAssertEqual(changed.id, "line")
        XCTAssertEqual(changed.unit, .ml)
        XCTAssertEqual(changed.basis, .asSold)
        XCTAssertTrue(changed.optional)
        XCTAssertNil(changed.lotID)
        XCTAssertNil(changed.nutritionReference)
        XCTAssertNil(changed.preparation)
        XCTAssertNil(changed.requiresStockMeasurement)
        XCTAssertNil(changed.stockQuantity)
        XCTAssertNil(changed.stockDeductionPending)
        XCTAssertNil(changed.stockDeductionReason)
        XCTAssertNil(changed.quantityConfidence)
        let lines = try CookingDraft.actualIngredients(lines: [changed], amounts: ["line": "50"])
        XCTAssertNoThrow(try CookingDraft.checkStock(lines: lines, state: store.state))
        var overdraw = changed; overdraw.quantity = 501
        XCTAssertThrowsError(try CookingDraft.checkStock(lines: [overdraw], state: store.state))
        XCTAssertEqual(store.state, before, "Stock review must remain read only, including an overdraw")
        try store.transaction { state in
            let batch = PreparedBatch(id: "batch", name: recipe.name, recipeSnapshot: recipe, actualIngredients: lines, nutrition: try NutritionEngine.estimate(lines, ingredients: state.ingredients))
            try InventoryEngine.prepare(state: &state, batch: batch, operationID: "prepare-replacement")
        }
        let reopened = try AppStore(container: container)
        XCTAssertEqual(reopened.state.recipes, [recipe])
        XCTAssertEqual(reopened.state.batches.first?.recipeSnapshot, recipe)
        XCTAssertEqual(reopened.state.batches.first?.actualIngredients, [changed])
        XCTAssertEqual(reopened.state.lots.first { $0.id == "curd-lot" }?.remainingQuantity, 100)
        XCTAssertEqual(reopened.state.lots.first { $0.id == "milk-lot" }?.remainingQuantity, 450)
        XCTAssertEqual(reopened.state.batches.first?.nutrition.values.calories, 30)
        XCTAssertEqual(reopened.state.batches.first?.nutrition.values.protein, 2)
        XCTAssertEqual(reopened.state.transactions.filter { $0.kind == .preparation }.map(\.ingredientID), ["milk"])
        XCTAssertTrue(reopened.state.consumptions.isEmpty)
    }

    func testReplacementRequiresExplicitPositiveQuantityAndPreservesNamedRawProteinIdentity() throws {
        let source = RecipeIngredient(id: "protein-line", ingredientID: "chicken", quantity: 180)
        let replacement = IngredientDefinition(id: "fish", name: "Fish")
        let ordinary = Recipe(name: "Ordinary", ingredients: [source])
        for invalid in ["", "-1", "0", "garbage"] {
            XCTAssertThrowsError(try CookingDraft.replacement(line: source, with: replacement, quantity: invalid, unit: .g, recipe: ordinary))
        }
        let marinated = Recipe(name: "Named raw portions", ingredients: [source], stage: .rawMarinated, rawProteinIngredientID: "chicken")
        XCTAssertThrowsError(try CookingDraft.replacement(line: source, with: replacement, quantity: "180", unit: .g, recipe: marinated))
        let seasoning = RecipeIngredient(ingredientID: "salt", quantity: 2)
        XCTAssertEqual(try CookingDraft.replacement(line: seasoning, with: replacement, quantity: "3", unit: .g, recipe: marinated).quantity, 3)
    }
}
