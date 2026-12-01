import XCTest
import SwiftData
import OpenMealCore
@testable import openMeal

@MainActor final class EstimatedNutritionPresentationTests: XCTestCase {
    func testCompleteGenericMacrosRemainProminentWithMissingSodium() {
        let estimate = NutritionEstimate(values: .init(calories: 420, protein: 35, carbohydrates: 45, fat: 12), warnings: ["Sodium unknown"], referenceKinds: [.genericEstimate])
        XCTAssertEqual(NutritionPresentation.status(estimate), "Estimated complete total")
        XCTAssertEqual(NutritionPresentation.nutrient("Calories", key: \.calories, unit: "kcal", estimate: estimate), "Calories: ≈420 kcal")
        XCTAssertEqual(NutritionPresentation.nutrient("Sodium", key: \.sodium, unit: "mg", estimate: estimate), "Sodium: Unknown")
        let partial = NutritionEstimate(knownValues: .init(calories: 300), referenceKinds: [.genericEstimate])
        XCTAssertEqual(NutritionPresentation.status(partial), "Known subtotal — nutrition incomplete")
        XCTAssertEqual(NutritionPresentation.nutrient("Calories", key: \.calories, unit: "kcal", estimate: partial), "Calories: Known subtotal 300 kcal")
    }
    func testProductLabelAndEstimatedServingProvenancePersistAcrossRelaunch() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        try store.transaction { state in
            state.ingredients = [.init(id: "egg", name: "Egg", defaultUnit: .count, nutrition: .init(calories: 143, protein: 12, carbohydrates: 1, fat: 10), servingWeightGrams: 50, source: "Synthetic generic reference", nutritionKind: .genericEstimate, servingWeightConfidence: .estimated, servingWeightSource: "Synthetic large egg")]
        }
        let relaunched = try AppStore(container: container)
        XCTAssertEqual(relaunched.state.ingredients, store.state.ingredients)
        let decoded = try DocumentExporter.restore(data: DocumentExporter.backup(state: relaunched.state))
        XCTAssertEqual(decoded.ingredients, store.state.ingredients)
        let estimate = try NutritionEngine.estimate([.init(ingredientID: "egg", quantity: 1, unit: .count)], ingredients: decoded.ingredients)
        XCTAssertEqual(estimate.values.calories, Decimal(string: "71.5"))
        XCTAssertEqual(NutritionPresentation.status(estimate), "Estimated complete total")
        let label = NutritionEstimate(values: .init(calories: 100, protein: 10, carbohydrates: 10, fat: 2), referenceKinds: [.productLabel])
        XCTAssertEqual(NutritionPresentation.status(label), "Product-label nutrition")
    }
}
