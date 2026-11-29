import XCTest
@testable import OpenMealCore

final class ContainerTests: XCTestCase {
    func prepared(portions: Decimal = 4, yield: Decimal? = 400, raw: Decimal = 100) throws -> StoreState {
        var s = StoreState()
        s.ingredients = [.init(id: "rice", name: "Rice", nutrition: .init(calories: 100, protein: 23), source: "Synthetic arithmetic fixture")]
        s.lots = [.init(id: "lot", ingredientID: "rice", originalQuantity: 500, remainingQuantity: 500, confidence: .exact)]
        let lines = [RecipeIngredient(id: "line", ingredientID: "rice", quantity: raw)]
        let recipe = Recipe(id: "recipe", name: "Rice", servings: portions, ingredients: lines)
        s.recipes = [recipe]
        let b = PreparedBatch(id: "parent", name: "Cooked rice", recipeSnapshot: recipe, actualIngredients: lines, originalPortions: portions, remainingPortions: portions, preparedQuantity: yield, remainingQuantity: yield, useByDate: "2026-12-01", imageID: nil, notes: "Keep chilled")
        try InventoryEngine.prepare(state: &s, batch: b, operationID: "prepare")
        return s
    }
    func testPortionSplitCreatesNamedContainerAndOnlyMovesPreparedFood() throws {
        var s = try prepared(); let lots = s.lots, rawRows = s.transactions.filter { $0.kind == .preparation }, parent = s.batches[0]
        try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: "lunch", name: "Lunch box", portions: 2, storage: "Refrigerator", operationID: "split")
        let child = try XCTUnwrap(s.batches.first { $0.id == "lunch" })
        XCTAssertEqual(s.lots, lots); XCTAssertEqual(s.transactions.filter { $0.kind == .preparation }, rawRows); XCTAssertTrue(s.consumptions.isEmpty)
        XCTAssertEqual(s.batches[0].remainingPortions, 2); XCTAssertEqual(s.batches[0].remainingQuantity, 200); XCTAssertEqual(s.batches[0].nutrition, parent.nutrition)
        XCTAssertEqual(child.name, "Lunch box"); XCTAssertEqual(child.originalPortions, 2); XCTAssertEqual(child.remainingPortions, 2); XCTAssertEqual(child.preparedQuantity, 200); XCTAssertEqual(child.remainingQuantity, 200)
        XCTAssertEqual(child.actualIngredients[0].quantity, 50); XCTAssertEqual(child.nutrition.values.protein, Decimal(string: "11.5")); XCTAssertNil(child.nutrition.values.fiber)
        XCTAssertEqual(child.recipeSnapshot, parent.recipeSnapshot); XCTAssertEqual(child.preparedAt, parent.preparedAt); XCTAssertEqual(child.useByDate, parent.useByDate); XCTAssertEqual(child.notes, parent.notes); XCTAssertNil(child.requirementID); XCTAssertNil(child.mealID)
        let rows = s.transactions.filter { $0.operationID == "split" }
        XCTAssertEqual(rows.count, 2); XCTAssertTrue(rows.allSatisfy { $0.kind == .transfer && $0.unit == .g }); XCTAssertEqual(rows.reduce(Decimal.zero) { $0 + $1.quantity }, 0)
        XCTAssertEqual(rows.first { $0.batchID == "parent" }?.quantity, -200); XCTAssertEqual(rows.first { $0.batchID == "lunch" }?.quantity, 200)
    }
    func testUnequalMeasuredContainersAndConsumptionConserveNutrition() throws {
        var s = try prepared(); let lots = s.lots
        try InventoryEngine.splitBatchWeight(state: &s, batchID: "parent", containerID: "small", name: "Small", quantity: 100, storage: "Freezer", operationID: "small")
        try InventoryEngine.splitBatchWeight(state: &s, batchID: "parent", containerID: "large", name: "Large", quantity: 300, storage: "Refrigerator", operationID: "large")
        XCTAssertEqual(s.batches.first { $0.id == "parent" }?.remainingQuantity, 0); XCTAssertEqual(s.batches.first { $0.id == "parent" }?.remainingPortions, 0)
        XCTAssertEqual(s.batches.first { $0.id == "small" }?.originalPortions, 1); XCTAssertEqual(s.batches.first { $0.id == "large" }?.originalPortions, 3)
        try InventoryEngine.consumeWeight(state: &s, batchID: "small", quantity: 100, operationID: "eat-small")
        try InventoryEngine.consume(state: &s, batchID: "large", portions: 3, mealID: nil, operationID: "eat-large")
        XCTAssertEqual(s.consumptions.compactMap { $0.nutrition.values.protein }.reduce(0, +), 23); XCTAssertEqual(s.lots, lots)
    }
    func testMeasuredThirdsUseExactYieldForNutritionAndDrainBothCapacities() throws {
        var s = try prepared(portions: 1, yield: 3, raw: 3)
        for index in 0..<3 {
            let id = "container-\(index)"
            try InventoryEngine.splitBatchWeight(state: &s, batchID: "parent", containerID: id, name: id, quantity: 1, storage: "Refrigerator", operationID: "split-\(index)")
            let child = try XCTUnwrap(s.batches.first { $0.id == id })
            XCTAssertEqual(child.nutrition.values.protein, Decimal(string: "0.23")); XCTAssertEqual(child.actualIngredients[0].quantity, 1)
            try InventoryEngine.consume(state: &s, batchID: id, portions: child.originalPortions, mealID: nil, operationID: "eat-\(index)")
            XCTAssertEqual(s.consumptions.last?.nutrition.values.protein, Decimal(string: "0.23"))
        }
        XCTAssertEqual(s.batches[0].remainingPortions, 0); XCTAssertEqual(s.batches[0].remainingQuantity, 0)
        XCTAssertEqual(s.consumptions.compactMap { $0.nutrition.values.protein }.reduce(0, +), Decimal(string: "0.69"))
    }
    func testSplitRetryAfterSerializationIsNoopAndChangedInputConflicts() throws {
        var s = try prepared()
        try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: "box", name: "Box", portions: 1, storage: "Freezer", operationID: "split")
        s = try CoreJSON.decoder().decode(StoreState.self, from: CoreJSON.encoder().encode(s)); let before = s
        try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: "box", name: "Box", portions: 1, storage: "Freezer", operationID: "split"); XCTAssertEqual(s, before)
        XCTAssertThrowsError(try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: "box", name: "Box", portions: 2, storage: "Freezer", operationID: "split")); XCTAssertEqual(s, before)
    }
    func testReverseRequiresUndoingContainerConsumptionAndKeepsHistory() throws {
        var s = try prepared(); let full = s.batches[0]
        try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: "box", name: "Box", portions: 1, storage: "Freezer", operationID: "split")
        try InventoryEngine.consume(state: &s, batchID: "box", portions: 1, mealID: nil, operationID: "eat")
        let before = s
        XCTAssertThrowsError(try InventoryEngine.reverse(state: &s, operationID: "split", reversalID: "undo-split")); XCTAssertEqual(s, before)
        try InventoryEngine.reverse(state: &s, operationID: "eat", reversalID: "undo-eat")
        s = try CoreJSON.decoder().decode(StoreState.self, from: CoreJSON.encoder().encode(s))
        try InventoryEngine.reverse(state: &s, operationID: "split", reversalID: "undo-split")
        XCTAssertEqual(s.batches, [full]); XCTAssertTrue(s.consumptions[0].reversed)
        let restored = try DocumentExporter.restore(data: DocumentExporter.backup(state: s)); XCTAssertEqual(restored, s)
        XCTAssertEqual(s.transactions.filter { $0.operationID == "undo-split" }.count, 2)
    }
    func testUnknownWeightAllowsPortionSplitButRejectsWeighedSplit() throws {
        var s = try prepared(yield: nil); let before = s
        XCTAssertThrowsError(try InventoryEngine.splitBatchWeight(state: &s, batchID: "parent", containerID: "box", name: "Box", quantity: 1, storage: "Freezer", operationID: "weight")); XCTAssertEqual(s, before)
        try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: "box", name: "Box", portions: 1, storage: "Freezer", operationID: "portions")
        XCTAssertNil(s.batches[1].preparedQuantity); XCTAssertNil(s.batches[1].remainingQuantity)
        XCTAssertTrue(s.transactions.filter { $0.operationID == "portions" }.allSatisfy { $0.unit == .count })
    }
    func testInvalidOrOverdrawnSplitRollsBackAndCannotReuseContainerID() throws {
        var s = try prepared(); let before = s
        for (id, name, portions, storage) in [("box", "Box", Decimal(5), "Freezer"), ("", "Box", 1, "Freezer"), ("box", " ", 1, "Freezer"), ("box", "Box", 0, "Freezer"), ("box", "Box", 1, " "), ("parent", "Box", 1, "Freezer")] {
            XCTAssertThrowsError(try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: id, name: name, portions: portions, storage: storage, operationID: "invalid")); XCTAssertEqual(s, before)
        }
        try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: "box", name: "Box", portions: 1, storage: "Freezer", operationID: "split")
        let split = s
        XCTAssertThrowsError(try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: "box", name: "Other", portions: 1, storage: "Freezer", operationID: "duplicate")); XCTAssertEqual(s, split)
    }
    func testNestedContainerTransferIsDependencyAndBalancedLedgerIsValidated() throws {
        var s = try prepared()
        try InventoryEngine.splitBatch(state: &s, batchID: "parent", containerID: "box", name: "Box", portions: 2, storage: "Freezer", operationID: "split")
        try InventoryEngine.splitBatch(state: &s, batchID: "box", containerID: "small", name: "Small", portions: 1, storage: "Fridge", operationID: "nested")
        XCTAssertThrowsError(try InventoryEngine.reverse(state: &s, operationID: "split", reversalID: "undo-split"))
        try InventoryEngine.reverse(state: &s, operationID: "nested", reversalID: "undo-nested")
        try InventoryEngine.reverse(state: &s, operationID: "split", reversalID: "undo-split")
        try InventoryEngine.validate(s)
        let index = try XCTUnwrap(s.transactions.firstIndex { $0.operationID == "split" && $0.quantity > 0 })
        s.transactions[index].quantity += 1
        XCTAssertThrowsError(try InventoryEngine.validate(s))
    }
}
