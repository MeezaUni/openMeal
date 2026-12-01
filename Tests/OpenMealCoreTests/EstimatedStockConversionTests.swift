import XCTest
@testable import OpenMealCore

final class EstimatedStockConversionTests: XCTestCase {
    func testEstimatedDensityAndServingConversionsCannotBecomeVerifiedStock() throws {
        let oil = IngredientDefinition(id: "oil", name: "Oil", densityGramsPerML: Decimal(string: "0.92"), densityConfidence: .estimated, densitySource: "Configured generic estimate")
        let summary = InventoryStock.summary(for: oil, lots: [.init(id: "g", ingredientID: "oil", remainingQuantity: 100, confidence: .exact), .init(id: "l", ingredientID: "oil", remainingQuantity: 1, unit: .l, confidence: .exact)])
        XCTAssertEqual(summary.knownQuantity, 1020); XCTAssertEqual(summary.groups[0].exactQuantity, 100); XCTAssertEqual(summary.groups[0].estimatedQuantity, 920)
        XCTAssertTrue(summary.hasEstimatedQuantity)
        let egg = IngredientDefinition(id: "egg", name: "Egg", servingWeightGrams: 50, servingWeightConfidence: .estimated, servingWeightSource: "Generic edible serving")
        let eggs = InventoryStock.summary(for: egg, lots: [.init(id: "eggs", ingredientID: "egg", remainingQuantity: 2, unit: .count, confidence: .exact)])
        XCTAssertEqual(eggs.groups[0].estimatedQuantity, 100)
        let count = InventoryStock.summary(for: egg, lots: [.init(id: "eggs", ingredientID: "egg", remainingQuantity: 2, unit: .count, confidence: .exact)], unit: .count)
        XCTAssertEqual(count.groups[0].exactQuantity, 2); XCTAssertFalse(count.hasEstimatedQuantity)
    }
}
