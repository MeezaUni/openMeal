import XCTest
@testable import OpenMealCore

final class AccountingTests: XCTestCase {
    func testReverseUnitConversionDividesTheAmountWithoutRoundingAReciprocal() throws {
        let ingredient = IngredientDefinition(id: "eggs", name: "Eggs", defaultUnit: .count, servingWeightGrams: 60)
        XCTAssertEqual(try UnitConverter.convert(360, from: .g, to: .count, ingredient: ingredient), 6)
        XCTAssertEqual(try UnitConverter.convert(Decimal(string: "0.36")!, from: .kg, to: .count, ingredient: ingredient), 6)
        XCTAssertEqual(try UnitConverter.convert(9, from: .tsp, to: .tbsp), 3)
        let bridged = IngredientDefinition(id: "pieces", name: "Pieces", defaultUnit: .count, densityGramsPerML: 3, conversions: ["ml:count": 3])
        XCTAssertEqual(try UnitConverter.convert(1, from: .g, to: .count, ingredient: bridged), 1)
    }
    func testOpeningStockPreservesUnknownsWithoutInventingPurchases() throws {
        var s = StoreState(); s.ingredients = [.init(id: "food", name: "Food")]
        let lot = InventoryLot(id: "existing", ingredientID: "food", confidence: .unknown)
        try InventoryEngine.addOpeningBalance(state: &s, lot: lot, operationID: "opening")
        XCTAssertNil(s.lots[0].remainingQuantity); XCTAssertNil(s.lots[0].originalQuantity)
        XCTAssertNil(s.lots[0].purchaseDate); XCTAssertNil(s.lots[0].price)
        XCTAssertEqual(s.transactions.count, 1); XCTAssertEqual(s.transactions[0].kind, .adjustment)
        XCTAssertTrue(s.transactions[0].reason.contains("unknown"))
        s = try DocumentExporter.restore(data: DocumentExporter.backup(state: s))
        let once = s
        try InventoryEngine.addOpeningBalance(state: &s, lot: lot, operationID: "opening")
        XCTAssertEqual(s, once)
        var changed = lot; changed.notes = "Different"
        XCTAssertThrowsError(try InventoryEngine.addOpeningBalance(state: &s, lot: changed, operationID: "opening"))
        XCTAssertEqual(s, once)
        try InventoryEngine.reverse(state: &s, operationID: "opening", reversalID: "undo-opening")
        XCTAssertTrue(s.lots.isEmpty)
    }
    func testOpeningStockUndoCannotEraseSubsequentPreparation() throws {
        var s = StoreState(); s.ingredients = [.init(id: "food", name: "Food")]
        let lot = InventoryLot(id: "existing", ingredientID: "food", originalQuantity: 500, remainingQuantity: 300, confidence: .estimated)
        try InventoryEngine.addOpeningBalance(state: &s, lot: lot, operationID: "opening")
        XCTAssertEqual(s.transactions[0].quantity, 300)
        try InventoryEngine.prepare(state: &s, batch: .init(id: "batch", name: "Food", actualIngredients: [.init(ingredientID: "food", quantity: 100)]), operationID: "prepare")
        let used = s
        XCTAssertThrowsError(try InventoryEngine.reverse(state: &s, operationID: "opening", reversalID: "undo-opening"))
        XCTAssertEqual(s, used); XCTAssertEqual(s.lots[0].remainingQuantity, 200)
        try InventoryEngine.reverse(state: &s, operationID: "prepare", reversalID: "undo-prepare")
        try InventoryEngine.reverse(state: &s, operationID: "opening", reversalID: "undo-opening")
        XCTAssertTrue(s.lots.isEmpty)
    }
    func testLotDetailCorrectionPreservesCurrentStockAndSupportsRetryAndUndo() throws {
        var state=StoreState();state.ingredients=[.init(id:"food",name:"Food")]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:500,remainingQuantity:500,confidence:.exact),operationID:"buy")
        try InventoryEngine.prepare(state:&state,batch:.init(id:"batch",name:"Food",actualIngredients:[.init(ingredientID:"food",quantity:200)]),operationID:"prepare")
        func correct(_ state:inout StoreState,price:Decimal=100) throws { try InventoryEngine.updateLotDetails(state:&state,lotID:"lot",purchaseDate:"2026-12-01",expiryDate:"2026-12-04",price:price,currency:"INR",notes:"From receipt",operationID:"details") }
        try correct(&state)
        XCTAssertEqual(state.lots[0].remainingQuantity,300);XCTAssertEqual(state.lots[0].originalQuantity,500)
        XCTAssertEqual(state.lots[0].price,100);XCTAssertEqual(state.lots[0].expiryDate,"2026-12-04");XCTAssertEqual(state.transactions.last?.quantity,0)
        let once=state;try correct(&state);XCTAssertEqual(state,once)
        XCTAssertThrowsError(try correct(&state,price:101));XCTAssertEqual(state,once)
        try InventoryEngine.reverse(state:&state,operationID:"details",reversalID:"undo-details")
        XCTAssertNil(state.lots[0].price);XCTAssertNil(state.lots[0].expiryDate);XCTAssertEqual(state.lots[0].remainingQuantity,300)
    }
    func testUnknownStockAndLaterPreparationCannotBeOverwrittenByLotDetailEdits() throws {
        var state=StoreState();state.ingredients=[.init(id:"food",name:"Food")]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",confidence:.unknown),operationID:"buy")
        try InventoryEngine.updateLotDetails(state:&state,lotID:"lot",purchaseDate:nil,expiryDate:"2026-12-04",price:nil,currency:"AED",notes:nil,operationID:"details")
        XCTAssertNil(state.lots[0].remainingQuantity);XCTAssertEqual(state.lots[0].confidence,.unknown);XCTAssertNil(state.lots[0].purchaseDate)
        let before=state
        XCTAssertThrowsError(try InventoryEngine.updateLotDetails(state:&state,lotID:"lot",purchaseDate:nil,expiryDate:"2026-02-30",price:nil,currency:"AED",notes:nil,operationID:"bad"));XCTAssertEqual(state,before)
        try InventoryEngine.reconcile(state:&state,lotID:"lot",actualQuantity:500,reason:"Measured",operationID:"measure")
        try InventoryEngine.prepare(state:&state,batch:.init(id:"batch",name:"Food",actualIngredients:[.init(ingredientID:"food",quantity:100)]),operationID:"prepare")
        let used=state
        XCTAssertThrowsError(try InventoryEngine.reverse(state:&state,operationID:"details",reversalID:"late-undo"));XCTAssertEqual(state,used)
        XCTAssertEqual(state.lots[0].remainingQuantity,400)
    }
    func testSpoilageKeepsIntakeSeparateAndSupportsRetriesAndReversal() throws {
        var state=StoreState();state.ingredients=[.init(id:"food",name:"Food")]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:1000,remainingQuantity:1000,confidence:.exact),operationID:"buy")
        try InventoryEngine.prepare(state:&state,batch:.init(id:"batch",name:"Food",actualIngredients:[.init(ingredientID:"food",quantity:200)],originalPortions:2,remainingPortions:2,preparedQuantity:400,remainingQuantity:400),operationID:"prepare")
        try InventoryEngine.waste(state:&state,batchID:nil,lotID:"lot",quantity:50,unit:.g,operationID:"spoiled-raw",isSpoilage:true)
        try InventoryEngine.waste(state:&state,batchID:"batch",lotID:nil,quantity:100,unit:.g,operationID:"spoiled-prepared",isSpoilage:true)
        XCTAssertEqual(state.lots[0].remainingQuantity,750);XCTAssertEqual(state.batches[0].remainingPortions,Decimal(string:"1.5"));XCTAssertEqual(state.batches[0].remainingQuantity,300)
        XCTAssertEqual(state.transactions.filter{$0.kind == .spoilage}.count,2);XCTAssertTrue(state.consumptions.isEmpty)
        let once=state
        try InventoryEngine.waste(state:&state,batchID:"batch",lotID:nil,quantity:100,unit:.g,operationID:"spoiled-prepared",isSpoilage:true)
        XCTAssertEqual(state,once)
        XCTAssertThrowsError(try InventoryEngine.waste(state:&state,batchID:"batch",lotID:nil,quantity:100,unit:.g,operationID:"spoiled-prepared"));XCTAssertEqual(state,once)
        try InventoryEngine.reverse(state:&state,operationID:"spoiled-prepared",reversalID:"undo-prepared")
        try InventoryEngine.reverse(state:&state,operationID:"spoiled-raw",reversalID:"undo-raw")
        XCTAssertEqual(state.lots[0].remainingQuantity,800);XCTAssertEqual(state.batches[0].remainingQuantity,400)
    }
    func testUnweighedPreparedSpoilageUsesPortionsWithoutInventingWeight() throws {
        var state=StoreState();state.ingredients=[.init(id:"food",name:"Food")]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:500,remainingQuantity:500,confidence:.exact),operationID:"buy")
        try InventoryEngine.prepare(state:&state,batch:.init(id:"batch",name:"Food",actualIngredients:[.init(ingredientID:"food",quantity:200)],originalPortions:2,remainingPortions:2),operationID:"prepare")
        try InventoryEngine.wastePortions(state:&state,batchID:"batch",portions:Decimal(string:"0.5")!,operationID:"spoil",isSpoilage:true)
        XCTAssertEqual(state.transactions.last?.kind,.spoilage);XCTAssertEqual(state.transactions.last?.unit,.count)
        XCTAssertEqual(state.batches[0].remainingPortions,Decimal(string:"1.5"));XCTAssertNil(state.batches[0].remainingQuantity)
        XCTAssertTrue(state.consumptions.isEmpty);XCTAssertEqual(state.lots[0].remainingQuantity,300)
    }
    func state(_ quantity: Decimal? = 100) -> StoreState {
        var s = StoreState()
        s.ingredients = [IngredientDefinition(id: "rice", name: "Rice", nutrition: .init(calories: 100, protein: 23, carbohydrates: 10, fat: 2), source: "User label")]
        s.lots = [InventoryLot(id: "lot", ingredientID: "rice", originalQuantity: quantity, remainingQuantity: quantity, confidence: quantity == nil ? .unknown : .exact)]
        return s
    }
    func batch(_ quantity: Decimal = 60) -> PreparedBatch {
        PreparedBatch(id: "batch", name: "Rice", actualIngredients: [.init(id: "line", ingredientID: "rice", quantity: quantity)], preparedAt: Date(timeIntervalSince1970: 0), originalPortions: 3, remainingPortions: 3, preparedQuantity: 90, remainingQuantity: 90)
    }
    func testNutritionScalesEachKnownNutrientWithoutInventingMissingValues() throws {
        let n = try NutritionEngine.estimate([.init(ingredientID: "rice", quantity: 200)], ingredients: state().ingredients)
        XCTAssertEqual(n.values.protein, 46); XCTAssertNil(n.values.fiber); XCTAssertFalse(n.warnings.isEmpty)
    }
    func testRawCookedMismatchIsUnknown() throws {
        let n = try NutritionEngine.estimate([.init(ingredientID: "rice", quantity: 100, basis: .cooked)], ingredients: state().ingredients)
        XCTAssertNil(n.values.calories); XCTAssertTrue(n.warnings.contains { $0.lowercased().contains("basis") })
    }
    func testMixedUnknownNutrientMakesWholeTotalUnknown() throws {
        let known = IngredientDefinition(id: "a", name: "A", nutrition: .init(protein: 23))
        let unknown = IngredientDefinition(id: "b", name: "B")
        let n = try NutritionEngine.estimate([.init(ingredientID: "a", quantity: 100), .init(ingredientID: "b", quantity: 100)], ingredients: [known, unknown])
        XCTAssertNil(n.values.protein)
    }
    func testConversionsRequireIngredientSpecificBridge() throws {
        XCTAssertEqual(try UnitConverter.convert(1, from: .kg, to: .g, ingredient: nil), 1000)
        XCTAssertThrowsError(try UnitConverter.convert(1, from: .count, to: .g, ingredient: nil))
        XCTAssertThrowsError(try UnitConverter.convert(1, from: .ml, to: .g, ingredient: nil))
        var i = state().ingredients[0]; i.servingWeightGrams = 50; i.densityGramsPerML = 2
        XCTAssertEqual(try UnitConverter.convert(2, from: .count, to: .ml, ingredient: i), 50)
    }
    func testPurchaseRetryPersistsAndChangedReuseConflicts() throws {
        var s = state(); let lot = InventoryLot(id: "new", ingredientID: "rice", originalQuantity: 25, remainingQuantity: 25, confidence: .exact)
        try InventoryEngine.purchase(state: &s, lot: lot, operationID: "purchase")
        s = try CoreJSON.decoder().decode(StoreState.self, from: CoreJSON.encoder().encode(s))
        let before = s; try InventoryEngine.purchase(state: &s, lot: lot, operationID: "purchase"); XCTAssertEqual(s, before)
        var changed = lot; changed.remainingQuantity = 24
        XCTAssertThrowsError(try InventoryEngine.purchase(state: &s, lot: changed, operationID: "purchase")); XCTAssertEqual(s, before)
    }
    func testPreparationConsumesRawOnceAndConsumptionOnlyUsesBatch() throws {
        var s = state(); let b = batch()
        try InventoryEngine.prepare(state: &s, batch: b, operationID: "prepare")
        try InventoryEngine.prepare(state: &s, batch: b, operationID: "prepare")
        XCTAssertEqual(s.lots[0].remainingQuantity, 40)
        try InventoryEngine.consume(state: &s, batchID: "batch", portions: 1, mealID: nil, operationID: "eat")
        XCTAssertEqual(s.lots[0].remainingQuantity, 40); XCTAssertEqual(s.batches[0].remainingPortions, 2)
        XCTAssertEqual(s.consumptions[0].nutrition.values.protein, Decimal(string: "4.6"))
    }
    func testFailedPreparationRollsBackEveryAllocation() throws {
        var s = state(50); var b = batch(40); b.actualIngredients.append(.init(ingredientID: "rice", quantity: 20))
        let before = s
        XCTAssertThrowsError(try InventoryEngine.prepare(state: &s, batch: b, operationID: "prepare")); XCTAssertEqual(s, before)
    }
    func testFEFOAndManualAllocation() throws {
        var s = state(); s.lots[0].expiryDate = "2026-12-20"
        s.lots.append(InventoryLot(id: "early", ingredientID: "rice", originalQuantity: 20, remainingQuantity: 20, confidence: .exact, expiryDate: "2026-12-01"))
        try InventoryEngine.prepare(state: &s, batch: batch(30), operationID: "prepare")
        XCTAssertEqual(s.lots[1].remainingQuantity, 0); XCTAssertEqual(s.lots[0].remainingQuantity, 90)
        var manual = batch(10); manual.id = "manual"; manual.actualIngredients[0].lotID = "lot"
        try InventoryEngine.prepare(state: &s, batch: manual, operationID: "manual")
        XCTAssertEqual(s.lots[0].remainingQuantity, 80)
    }
    func testUnknownStockCannotSilentlySupplyPreparation() throws {
        var s = state(nil); let before = s
        XCTAssertThrowsError(try InventoryEngine.prepare(state: &s, batch: batch(), operationID: "prepare")); XCTAssertEqual(s, before)
        try InventoryEngine.reconcile(state: &s, lotID: "lot", actualQuantity: 80, reason: "Weighed", operationID: "count")
        XCTAssertEqual(s.lots[0].remainingQuantity, 80); XCTAssertEqual(s.lots[0].confidence, .exact)
        try InventoryEngine.reverse(state: &s, operationID: "count", reversalID: "undo-count")
        XCTAssertNil(s.lots[0].remainingQuantity); XCTAssertEqual(s.lots[0].confidence, .unknown)
    }
    func testWeightConsumptionAndWasteShareOneCapacity() throws {
        var s = state(); try InventoryEngine.prepare(state: &s, batch: batch(), operationID: "prepare")
        try InventoryEngine.consumeWeight(state: &s, batchID: "batch", quantity: 30, operationID: "eat", mealID: nil)
        XCTAssertEqual(s.batches[0].remainingPortions, 2)
        try InventoryEngine.waste(state: &s, batchID: "batch", lotID: nil, quantity: 30, unit: .g, operationID: "waste")
        XCTAssertEqual(s.batches[0].remainingPortions, 1)
        let before = s
        XCTAssertThrowsError(try InventoryEngine.consume(state: &s, batchID: "batch", portions: 2, mealID: nil, operationID: "over")); XCTAssertEqual(s, before)
    }
    func testReversalBlocksDependenciesThenRestoresAfterRestart() throws {
        var s = state(); try InventoryEngine.prepare(state: &s, batch: batch(), operationID: "prepare")
        try InventoryEngine.consume(state: &s, batchID: "batch", portions: 1, mealID: nil, operationID: "eat")
        let before = s
        XCTAssertThrowsError(try InventoryEngine.reverse(state: &s, operationID: "prepare", reversalID: "undo-prepare")); XCTAssertEqual(s, before)
        s = try CoreJSON.decoder().decode(StoreState.self, from: CoreJSON.encoder().encode(s))
        try InventoryEngine.reverse(state: &s, operationID: "eat", reversalID: "undo-eat")
        XCTAssertTrue(s.consumptions[0].reversed); XCTAssertEqual(s.batches[0].remainingPortions, 3)
        try InventoryEngine.reverse(state: &s, operationID: "prepare", reversalID: "undo-prepare")
        XCTAssertEqual(s.lots[0].remainingQuantity, 100); XCTAssertTrue(s.batches.isEmpty)
        let reversed = s
        try InventoryEngine.reverse(state: &s, operationID: "prepare", reversalID: "undo-prepare"); XCTAssertEqual(s, reversed)
    }
    func testNutritionSnapshotDoesNotChangeAfterIngredientEdit() throws {
        var s = state(); try InventoryEngine.prepare(state: &s, batch: batch(), operationID: "prepare")
        s.ingredients[0].nutrition.protein = 999
        try InventoryEngine.consume(state: &s, batchID: "batch", portions: 1, mealID: nil, operationID: "eat")
        XCTAssertEqual(s.consumptions[0].nutrition.values.protein, Decimal(string: "4.6"))
    }
    func testReversalRestoresMealStatuses() throws {
        var s = state(); s.recipes = [.init(id: "recipe", name: "Recipe")]; s.plans = [.init(id: "plan", name: "Plan", startDate: "2026-11-29", endDate: "2026-11-29")]
        s.meals = [.init(id: "meal", planID: "plan", recipeID: "recipe", name: "Meal", date: "2026-11-29", time: "12:00", servings: 3)]
        var b = batch(); b.mealID = "meal"
        try InventoryEngine.prepare(state: &s, batch: b, operationID: "prepare"); XCTAssertEqual(s.meals[0].status, .prepared)
        try InventoryEngine.consume(state: &s, batchID: "batch", portions: 1, mealID: "meal", operationID: "eat"); XCTAssertEqual(s.meals[0].status, .partiallyConsumed)
        try InventoryEngine.reverse(state: &s, operationID: "eat", reversalID: "undo-eat"); XCTAssertEqual(s.meals[0].status, .prepared)
        try InventoryEngine.reverse(state: &s, operationID: "prepare", reversalID: "undo-prepare"); XCTAssertEqual(s.meals[0].status, .planned); XCTAssertNil(s.meals[0].batchID)
    }
    func testValidationRejectsNegativeAndDanglingHistory() throws {
        var s = state(-1); XCTAssertThrowsError(try InventoryEngine.validate(s))
        s = state(); s.transactions = [.init(operationID: "missing", kind: .waste, lotID: "gone", quantity: 1, unit: .g)]
        XCTAssertThrowsError(try InventoryEngine.validate(s))
    }
    func testInvalidPurchaseCannotPublishAnyState() throws {
        var s = state(); let before = s
        let bad = InventoryLot(id: "bad", ingredientID: "rice", originalQuantity: -1, remainingQuantity: -1, confidence: .exact)
        XCTAssertThrowsError(try InventoryEngine.purchase(state: &s, lot: bad, operationID: "bad")); XCTAssertEqual(s, before)
    }
    func testRawWasteIsReversibleAndNeverAllowsOverdraw() throws {
        var s = state()
        try InventoryEngine.waste(state: &s, batchID: nil, lotID: "lot", quantity: 20, unit: .g, operationID: "waste")
        XCTAssertEqual(s.lots[0].remainingQuantity, 80)
        let before = s
        XCTAssertThrowsError(try InventoryEngine.waste(state: &s, batchID: nil, lotID: "lot", quantity: 81, unit: .g, operationID: "over")); XCTAssertEqual(s, before)
        try InventoryEngine.reverse(state: &s, operationID: "waste", reversalID: "undo"); XCTAssertEqual(s.lots[0].remainingQuantity, 100)
    }
    func testExplicitPinchConversionAndUnknownNutritionConversion() throws {
        var ingredient = state().ingredients[0]; ingredient.conversions = ["pinch:g": Decimal(string: "0.3")!]
        XCTAssertEqual(try UnitConverter.convert(2, from: .pinch, to: .g, ingredient: ingredient), Decimal(string: "0.6"))
        let n = try NutritionEngine.estimate([.init(ingredientID: "rice", quantity: 2, unit: .count)], ingredients: [ingredient])
        XCTAssertNil(n.values.protein); XCTAssertFalse(n.warnings.isEmpty)
    }
    func testStorageTransferDoesNotChangeQuantityAndCanBeReversed() throws {
        var s = state()
        try InventoryEngine.transfer(state: &s, lotID: "lot", batchID: nil, storage: "Freezer", operationID: "move")
        XCTAssertEqual(s.lots[0].storage, "Freezer"); XCTAssertEqual(s.lots[0].remainingQuantity, 100)
        try InventoryEngine.reverse(state: &s, operationID: "move", reversalID: "undo"); XCTAssertEqual(s.lots[0].storage, "Pantry")
    }
    func testExternalLogPreservesUnknownNutritionAndNeverUsesPantry() throws {
        var s = state(); let before = s.lots
        let log = ConsumptionLog(id: "external", operationID: "external", name: "Restaurant meal", nutrition: .init(warnings: ["Unknown label"]), external: true)
        try InventoryEngine.logExternal(state: &s, log: log, operationID: "external")
        try InventoryEngine.logExternal(state: &s, log: log, operationID: "external")
        XCTAssertEqual(s.lots, before); XCTAssertEqual(s.consumptions.count, 1); XCTAssertNil(s.consumptions[0].nutrition.values.calories)
        try InventoryEngine.reverse(state: &s, operationID: "external", reversalID: "undo"); XCTAssertTrue(s.consumptions[0].reversed)
    }
    func testMarkUnknownDoesNotFabricateZeroAndReversalRestoresExactValue() throws {
        var s = state()
        try InventoryEngine.markUnknown(state: &s, lotID: "lot", reason: "Unmeasured use", operationID: "unknown")
        XCTAssertNil(s.lots[0].remainingQuantity); XCTAssertEqual(s.lots[0].confidence, .unknown)
        try InventoryEngine.reverse(state: &s, operationID: "unknown", reversalID: "undo")
        XCTAssertEqual(s.lots[0].remainingQuantity, 100); XCTAssertEqual(s.lots[0].confidence, .exact)
    }
    func testValidationRejectsActiveLedgerReferencingRemovedHistoricalLot() throws {
        var s = state(); let purchase = InventoryLot(id: "new", ingredientID: "rice", originalQuantity: 25, remainingQuantity: 25, confidence: .exact)
        try InventoryEngine.purchase(state: &s, lot: purchase, operationID: "purchase")
        try InventoryEngine.reverse(state: &s, operationID: "purchase", reversalID: "undo")
        s.receipts.append(.init(id: "forged", fingerprint: "forged"))
        s.transactions.append(.init(operationID: "forged", kind: .waste, ingredientID: "rice", lotID: "new", quantity: -1, unit: .g))
        XCTAssertThrowsError(try InventoryEngine.validate(s))
    }
    func testValidationRejectsFalseReversedConsumptionAndBadLedgerSign() throws {
        var s = state(); try InventoryEngine.prepare(state: &s, batch: batch(), operationID: "prepare")
        try InventoryEngine.consume(state: &s, batchID: "batch", portions: 1, mealID: nil, operationID: "eat")
        s.consumptions[0].reversed = true
        XCTAssertThrowsError(try InventoryEngine.validate(s))
        s.consumptions[0].reversed = false; s.transactions[0].quantity = 60
        XCTAssertThrowsError(try InventoryEngine.validate(s))
    }
    func testMealCompletesAtOwnServingsWhileBatchRetainsLeftovers() throws {
        var s = state(); s.recipes = [.init(id: "recipe", name: "Recipe")]; s.plans = [.init(id: "plan", name: "Plan", startDate: "2026-11-29", endDate: "2026-11-29")]
        s.meals = [.init(id: "meal", planID: "plan", recipeID: "recipe", name: "Meal", date: "2026-11-29", time: "12:00", servings: 1)]
        var b = batch(); b.mealID = "meal"
        try InventoryEngine.prepare(state: &s, batch: b, operationID: "prepare")
        try InventoryEngine.consume(state: &s, batchID: "batch", portions: Decimal(string: "0.5")!, mealID: "meal", operationID: "half")
        XCTAssertEqual(s.meals[0].status, .partiallyConsumed)
        try InventoryEngine.consume(state: &s, batchID: "batch", portions: Decimal(string: "0.5")!, mealID: "meal", operationID: "other-half")
        XCTAssertEqual(s.meals[0].status, .consumed); XCTAssertEqual(s.batches[0].remainingPortions, 2)
        try InventoryEngine.reverse(state: &s, operationID: "other-half", reversalID: "undo-half")
        XCTAssertEqual(s.meals[0].status, .partiallyConsumed)
    }
    func testReversedPreparationHistoryCanBeBackedUpAndRestored() throws {
        var s = state(); try InventoryEngine.prepare(state: &s, batch: batch(), operationID: "prepare")
        try InventoryEngine.consume(state: &s, batchID: "batch", portions: 1, mealID: nil, operationID: "eat")
        try InventoryEngine.reverse(state: &s, operationID: "eat", reversalID: "undo-eat")
        try InventoryEngine.reverse(state: &s, operationID: "prepare", reversalID: "undo-prepare")
        let backup = try DocumentExporter.backup(state: s)
        let restored = try DocumentExporter.restore(data: backup)
        XCTAssertTrue(restored.batches.isEmpty); XCTAssertTrue(restored.consumptions[0].reversed)
        XCTAssertEqual(restored.transactions.count, s.transactions.count)
    }
    func testRepeatedWeighedThirdsExhaustsYieldAndKeepsExactNutrition() throws {
        var s = state(); var b = batch(3); b.originalPortions = 1; b.remainingPortions = 1; b.preparedQuantity = 3; b.remainingQuantity = 3
        try InventoryEngine.prepare(state: &s, batch: b, operationID: "prepare")
        for index in 0..<3 {
            try InventoryEngine.consumeWeight(state: &s, batchID: "batch", quantity: 1, operationID: "eat-\(index)")
            XCTAssertEqual(s.consumptions[index].nutrition.values.protein, Decimal(string: "0.23"))
        }
        XCTAssertEqual(s.batches[0].remainingQuantity, 0); XCTAssertEqual(s.batches[0].remainingPortions, 0); XCTAssertEqual(s.batches[0].status, "consumed")
    }
    func testPortionWasteUsesWeighedBatchCapacityWithoutCountMassConversion() throws {
        var s = state(); try InventoryEngine.prepare(state: &s, batch: batch(), operationID: "prepare")
        try InventoryEngine.wastePortions(state: &s, batchID: "batch", portions: 1, operationID: "waste")
        XCTAssertEqual(s.batches[0].remainingPortions, 2); XCTAssertEqual(s.batches[0].remainingQuantity, 60); XCTAssertTrue(s.consumptions.isEmpty)
        try InventoryEngine.reverse(state: &s, operationID: "waste", reversalID: "undo")
        XCTAssertEqual(s.batches[0].remainingQuantity, 90)
    }
    func testValidationRejectsConsumptionWithoutLedgerAndInconsistentDepletion() throws {
        var s = state(); s.receipts.append(.init(id: "forged", fingerprint: "forged"))
        s.consumptions.append(.init(operationID: "forged", name: "No ledger", nutrition: .init(), external: true))
        XCTAssertThrowsError(try InventoryEngine.validate(s))
        s = state(); var b = batch(); b.remainingQuantity = 0; s.batches = [b]
        XCTAssertThrowsError(try InventoryEngine.validate(s))
    }
}
