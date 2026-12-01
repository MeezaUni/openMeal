import XCTest
@testable import OpenMealCore

final class EstimatedNutritionTests: XCTestCase {
    func testStandardEggServingEstimatesAndMeasuredGramsOverrideWithoutChangingStock() throws {
        let egg = IngredientDefinition(id: "egg", name: "Egg", defaultUnit: .count, nutrition: .init(calories: 143, protein: Decimal(string: "12.56")!, carbohydrates: Decimal(string: "0.72")!, fat: Decimal(string: "9.51")!), servingWeightGrams: 50, source: "USDA SR28 egg", nutritionKind: .genericEstimate, servingWeightConfidence: .estimated, servingWeightSource: "USDA large egg edible portion")
        let count = try NutritionEngine.estimate([.init(ingredientID: "egg", quantity: 2, unit: .count)], ingredients: [egg])
        XCTAssertEqual(count.values.calories, 143)
        XCTAssertTrue(count.hasCompleteMacros)
        XCTAssertTrue(count.hasEstimates)
        XCTAssertTrue(count.warnings.contains { $0.contains("estimated serving weight") && $0.contains("50") })
        let measured = try NutritionEngine.estimate([.init(ingredientID: "egg", quantity: 120, unit: .g)], ingredients: [egg])
        XCTAssertEqual(measured.values.calories, Decimal(string: "171.6"))
        XCTAssertFalse(measured.warnings.contains { $0.contains("estimated serving weight") })
        XCTAssertEqual(egg.servingWeightGrams, 50)
    }
    func testMissingTraceNutrientsDoNotHideCompleteMacrosAndKindsSurviveScaling() throws {
        let food = IngredientDefinition(id: "food", name: "Labelled food", nutrition: .init(calories: 200, protein: 10, carbohydrates: 20, fat: 8), source: "Verified test label", nutritionKind: .productLabel)
        let estimate = try NutritionEngine.estimate([.init(ingredientID: "food", quantity: 100)], ingredients: [food])
        XCTAssertTrue(estimate.hasCompleteMacros)
        XCTAssertFalse(estimate.hasEstimates)
        XCTAssertEqual(estimate.referenceKinds, [.productLabel])
        XCTAssertNil(estimate.values.sodium)
        let scaled = NutritionEngine.scale(estimate, numerator: 1, denominator: 2)
        XCTAssertEqual(scaled.values.calories, 100)
        XCTAssertEqual(scaled.referenceKinds, [.productLabel])
        let combined = NutritionEngine.combine([estimate, .init(values: .init(calories: 20, protein: 1, carbohydrates: 2, fat: 1), referenceKinds: [.genericEstimate])])
        XCTAssertTrue(combined.hasEstimates)
        XCTAssertTrue(combined.hasCompleteMacros)
        let partial = NutritionEngine.combine([estimate, .init()])
        XCTAssertFalse(partial.hasCompleteMacros)
        XCTAssertEqual(partial.knownValues?.calories, 200)
    }
    func testEstimatedOilDensityIsExplicitAndNeverAssumesOneMillilitreIsOneGram() throws {
        let oil = IngredientDefinition(id: "oil", name: "Oil", nutrition: .init(calories: 884, protein: 0, carbohydrates: 0, fat: 100), densityGramsPerML: Decimal(string: "0.92"), source: "Generic oil", nutritionKind: .genericEstimate, densityConfidence: .estimated, densitySource: "Configured test estimate")
        let estimate = try NutritionEngine.estimate([.init(ingredientID: "oil", quantity: 10, unit: .ml)], ingredients: [oil])
        XCTAssertEqual(estimate.values.fat, Decimal(string: "9.2"))
        XCTAssertTrue(estimate.warnings.contains { $0.contains("estimated density") && $0.contains("Configured test estimate") })
        XCTAssertEqual(try UnitConverter.convert(1, from: .l, to: .g, ingredient: oil), 920)
    }
    func testStandardFruitEstimateAllowsFractionalCountsAndMeasuredOverride() throws {
        let banana = IngredientDefinition(id: "banana", name: "Banana", defaultUnit: .count, nutrition: .init(calories: 89, protein: 1, carbohydrates: 23, fat: 0), servingWeightGrams: 118, source: "USDA medium banana", nutritionKind: .genericEstimate, servingWeightConfidence: .estimated, servingWeightSource: "USDA SR28 medium edible banana")
        let half = try NutritionEngine.estimate([.init(ingredientID: "banana", quantity: Decimal(string: "0.5")!, unit: .count)], ingredients: [banana])
        XCTAssertEqual(half.values.calories, Decimal(string: "52.51"))
        XCTAssertEqual(try UnitConverter.convert(Decimal(string: "0.5")!, from: .count, to: .g, ingredient: banana), 59)
        let measured = try NutritionEngine.estimate([.init(ingredientID: "banana", quantity: 80)], ingredients: [banana])
        XCTAssertEqual(measured.values.calories, Decimal(string: "71.2"))
        XCTAssertFalse(measured.warnings.contains { $0.contains("estimated serving weight") })
        let saved = try CoreJSON.decoder().decode(NutritionEstimate.self, from: CoreJSON.encoder().encode(half))
        XCTAssertEqual(saved, half)
        XCTAssertEqual(NutritionEngine.scale(saved, numerator: 2, denominator: 1).values.calories, Decimal(string: "105.02"))
    }
    func testEstimatedActualQuantityKeepsLabelReferenceButMarksResultEstimated() throws {
        let food = IngredientDefinition(id: "food", name: "Labelled food", nutrition: .init(calories: 100, protein: 5, carbohydrates: 10, fat: 4), source: "Synthetic label", nutritionKind: .productLabel)
        var line = RecipeIngredient(ingredientID: "food", quantity: 30)
        line.quantityConfidence = .estimated
        let estimate = try NutritionEngine.estimate([line], ingredients: [food])
        XCTAssertTrue(estimate.hasEstimates)
        XCTAssertTrue(estimate.hasCompleteMacros)
        XCTAssertEqual(estimate.referenceKinds, [.genericEstimate, .productLabel])
        XCTAssertTrue(estimate.warnings.contains { $0.contains("quantity is an explicitly recorded estimate") })
    }
    func testLegacyCodableDoesNotAddNewProvenanceFields() throws {
        let old = IngredientDefinition(id: "old", name: "Old")
        let ingredientJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: CoreJSON.encoder().encode(old)) as? [String: Any])
        for key in ["nutritionKind", "servingWeightConfidence", "servingWeightSource", "densityConfidence", "densitySource"] { XCTAssertNil(ingredientJSON[key]) }
        let oldEstimate = NutritionEstimate(values: .init(calories: 100))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: CoreJSON.encoder().encode(oldEstimate)) as? [String: Any])
        XCTAssertNil(json["referenceKinds"])
        XCTAssertEqual(try CoreJSON.decoder().decode(NutritionEstimate.self, from: CoreJSON.encoder().encode(oldEstimate)), oldEstimate)
    }
}
