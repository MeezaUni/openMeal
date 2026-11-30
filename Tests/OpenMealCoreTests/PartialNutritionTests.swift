import XCTest
@testable import OpenMealCore

final class PartialNutritionTests: XCTestCase {
    let food = IngredientDefinition(id: "food", name: "Food", nutrition: .init(calories: 200, protein: 20, carbohydrates: 0, fat: 5), source: "Test label")
    let spice = IngredientDefinition(id: "spice", name: "Spice")

    func testMissingSpicePreservesIndependentKnownSubtotalsInEitherOrder() throws {
        let lines = [RecipeIngredient(ingredientID: "food", quantity: 200), .init(ingredientID: "spice", quantity: 1)]
        for order in [lines, lines.reversed().map { $0 }] {
            let n = try NutritionEngine.estimate(order, ingredients: [food, spice])
            XCTAssertNil(n.values.calories)
            XCTAssertEqual(n.knownValues?.calories, 400)
            XCTAssertEqual(n.knownValues?.protein, 40)
            XCTAssertEqual(n.knownValues?.carbohydrates, 0)
            XCTAssertNil(n.knownValues?.fiber)
            XCTAssertTrue(n.warnings.contains { $0.contains("Spice") && $0.contains("calories") })
        }
    }

    func testBasisAndConversionFailuresDoNotEraseOtherIngredients() throws {
        for missing in [RecipeIngredient(ingredientID: "spice", quantity: 1, basis: .cooked), .init(ingredientID: "spice", quantity: 1, unit: .pinch)] {
            let n = try NutritionEngine.estimate([missing, .init(ingredientID: "food", quantity: 100)], ingredients: [food, spice])
            XCTAssertNil(n.values.calories)
            XCTAssertEqual(n.knownValues?.calories, 200)
        }
    }

    func testAllUnknownHasNoNumericSubtotal() throws {
        let n = try NutritionEngine.estimate([.init(ingredientID: "spice", quantity: 1)], ingredients: [spice])
        XCTAssertNil(n.values.calories)
        XCTAssertNil(n.knownValues?.calories)
    }

    func testScaleKeepsPartialAndLegacyUnknownSnapshotsDistinct() {
        let partial = NutritionEstimate(warnings: ["Spice unknown"], knownValues: .init(calories: 400, protein: 40))
        let n = NutritionEngine.scale(partial, numerator: 1, denominator: 4)
        XCTAssertNil(n.values.calories)
        XCTAssertEqual(n.knownValues?.calories, 100)
        XCTAssertEqual(n.knownValues?.protein, 10)
        XCTAssertEqual(n.warnings, partial.warnings)
        XCTAssertNil(NutritionEngine.scale(.init(), numerator: 1, denominator: 4).knownValues)
    }

    func testReferenceFillsOnlyMissingNutrientsAndIdentifiesGenericSource() throws {
        var line = RecipeIngredient(ingredientID: "food", quantity: 200)
        line.nutritionReference = .init(values: .init(calories: 999, protein: 999, fiber: 3), basis: .raw, source: "Generic test reference", kind: .genericEstimate)
        let n = try NutritionEngine.estimate([line], ingredients: [food])
        XCTAssertEqual(n.values.calories, 400)
        XCTAssertEqual(n.values.protein, 40)
        XCTAssertEqual(n.values.fiber, 6)
        XCTAssertTrue(n.warnings.contains { $0.lowercased().contains("generic") && $0.contains("Generic test reference") })
    }

    func testReferenceCannotInventBasisOrUnitConversion() throws {
        for reference in [NutritionReference(values: .init(calories: 20), basis: .cooked, source: "Test"), .init(values: .init(calories: 20), referenceUnit: .count, basis: .raw, source: "Test")] {
            var line = RecipeIngredient(ingredientID: "spice", quantity: 1)
            line.nutritionReference = reference
            let n = try NutritionEngine.estimate([line], ingredients: [spice])
            XCTAssertNil(n.values.calories)
            XCTAssertNil(n.knownValues?.calories)
            XCTAssertFalse(n.warnings.isEmpty)
        }
    }

    func testDailyTotalsKeepKnownLogAlongsideLegacyUnknown() throws {
        var state = StoreState()
        state.consumptions = [
            .init(operationID: "a", timestamp: Date(timeIntervalSince1970: 0), name: "Known", nutrition: .init(values: .init(calories: 100, protein: 10))),
            .init(operationID: "b", timestamp: Date(timeIntervalSince1970: 0), name: "Unknown", nutrition: .init())
        ]
        let day = try XCTUnwrap(StatisticsEngine.dailyNutrition(state: state, from: "1970-01-01", through: "1970-01-01", timeZone: "UTC").first)
        XCTAssertNil(day.consumed.values.calories)
        XCTAssertEqual(day.consumed.knownValues?.calories, 100)
    }

    func testPlannedNestedBatchInputsUseSourcePortionsWithoutEmptyIngredientWarning() throws {
        var state = StoreState()
        state.ingredients = [food]
        state.recipes = [
            .init(id: "base", name: "Base", servings: 4, ingredients: [.init(ingredientID: "food", quantity: 200)]),
            .init(id: "middle", name: "Middle", servings: 2, batchInputs: [.init(recipeID: "base", portions: 2)]),
            .init(id: "final", name: "Final", servings: 2, batchInputs: [.init(recipeID: "middle", portions: 1)])
        ]
        state.meals = [.init(planID: "plan", recipeID: "final", name: "Final", date: "1970-01-01", time: "12:00", timeZone: "UTC", servings: 1)]
        let day = try XCTUnwrap(StatisticsEngine.dailyNutrition(state: state, from: "1970-01-01", through: "1970-01-01", timeZone: "UTC").first)
        XCTAssertEqual(day.planned.values.calories, 50)
        XCTAssertFalse(day.planned.warnings.contains { $0.contains("No ingredient") })
    }

    func testPlannedBatchCycleFailsExplicitly() throws {
        var state = StoreState()
        state.recipes = [.init(id: "loop", name: "Loop", batchInputs: [.init(recipeID: "loop", portions: 1)])]
        state.meals = [.init(planID: "plan", recipeID: "loop", name: "Loop", date: "1970-01-01", time: "12:00", timeZone: "UTC")]
        XCTAssertThrowsError(try StatisticsEngine.dailyNutrition(state: state, from: "1970-01-01", through: "1970-01-01", timeZone: "UTC"))
    }

    func testOldSnapshotRoundTripDoesNotAddSubtotals() throws {
        let data = Data(#"{"values":{"calories":100},"warnings":[]}"#.utf8)
        let n = try CoreJSON.decoder().decode(NutritionEstimate.self, from: data)
        XCTAssertNil(n.knownValues)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: CoreJSON.encoder().encode(n)) as? [String: Any])
        XCTAssertNil(object["knownValues"])
    }
}
