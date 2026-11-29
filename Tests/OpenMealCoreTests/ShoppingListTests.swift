import XCTest
@testable import OpenMealCore

final class ShoppingListTests: XCTestCase {
    func testExactMassPackageNeverDoublesAWholeCountShortageOrItsPrice() throws {
        var s = try fixture()
        s.ingredients[0].defaultUnit = .count; s.ingredients[0].servingWeightGrams = 60
        s.ingredients[0].shoppingPreference = .init(unit: .g, packageQuantity: 360, packagePrice: 80, currency: "INR")
        s.recipes[0].ingredients[0].quantity = 6; s.recipes[0].ingredients[0].unit = .count
        let now = try DateRules.instant(date: "2026-12-01", time: "08:00", timeZone: s.settings.timeZone)
        let exact = try ShoppingListPlanner.preview(state: s, now: now)
        XCTAssertEqual(exact.needs[0].shortage, 6); XCTAssertEqual(exact.needs[0].suggestedPurchase, 6)
        XCTAssertEqual(exact.needs[0].estimatedPrice, 80)
        s.recipes[0].ingredients[0].quantity = Decimal(string: "6.000000000000000000000000000001")!
        let over = try ShoppingListPlanner.preview(state: s, now: now)
        XCTAssertEqual(over.needs[0].suggestedPurchase, 12); XCTAssertEqual(over.needs[0].estimatedPrice, 160)
        s.recipes[0].ingredients[0].quantity = 6
        try ShoppingListPlanner.apply(state: &s, preview: ShoppingListPlanner.preview(state: s, now: now))
        XCTAssertEqual(s.shopping[0].quantity, 6); XCTAssertTrue(s.lots.isEmpty); XCTAssertTrue(s.transactions.isEmpty)
        s.shopping = []; s.ingredients[0].servingWeightGrams = nil; s.ingredients[0].densityGramsPerML = 3
        s.ingredients[0].conversions = ["ml:count": 3]; s.ingredients[0].shoppingPreference?.packageQuantity = 1
        s.recipes[0].ingredients[0].quantity = 1
        let bridged = try ShoppingListPlanner.preview(state: s, now: now)
        XCTAssertEqual(bridged.needs[0].suggestedPurchase, 1); XCTAssertEqual(bridged.needs[0].estimatedPrice, 80)
    }
    func testStapleReserveAndPackageSuggestionsIncludeUnscheduledIngredients() throws {
        var s = try fixture()
        s.ingredients[0].shoppingPreference = .init(unit: .g, minimumQuantity: 100, packageQuantity: 500, preferredStore: "Market", packagePrice: 80, currency: "INR")
        s.ingredients.append(.init(id: "staple", name: "Rice", shoppingPreference: .init(unit: .kg, minimumQuantity: 1, packageQuantity: 2)))
        s.lots = [.init(id: "lot", ingredientID: "food", remainingQuantity: 50, confidence: .exact)]
        let now = try DateRules.instant(date: "2026-12-01", time: "08:00", timeZone: s.settings.timeZone)
        let before = s, preview = try ShoppingListPlanner.preview(state: s, now: now)
        XCTAssertEqual(s, before)
        let food = try XCTUnwrap(preview.needs.first { $0.ingredientID == "food" })
        XCTAssertEqual(food.required, 200); XCTAssertEqual(food.available, 50); XCTAssertEqual(food.shortage, 150)
        XCTAssertEqual(food.suggestedPurchase, 500); XCTAssertEqual(food.estimatedPrice, 80)
        XCTAssertEqual(food.preferredStore, "Market"); XCTAssertEqual(food.currency, "INR")
        let rice = try XCTUnwrap(preview.needs.first { $0.ingredientID == "staple" })
        XCTAssertEqual(rice.shortage, 1000); XCTAssertEqual(rice.suggestedPurchase, 2000); XCTAssertNil(rice.estimatedPrice)
        try ShoppingListPlanner.apply(state: &s, preview: preview)
        XCTAssertEqual(s.shopping.first { $0.ingredientID == "food" }?.quantity, 500)
        XCTAssertEqual(s.shopping.first { $0.ingredientID == "food" }?.store, "Market")
        XCTAssertEqual(s.lots, before.lots); XCTAssertEqual(s.transactions, before.transactions)
        let restored = try DocumentExporter.restore(data: DocumentExporter.backup(state: s))
        XCTAssertEqual(restored.ingredients, s.ingredients)
    }
    func testPackageRoundingIsDecimalAndUnknownStockNeverOffsetsStapleDemand() throws {
        var s = StoreState()
        s.ingredients = [.init(id: "food", name: "Food", shoppingPreference: .init(unit: .g, minimumQuantity: Decimal(string: "0.3"), packageQuantity: Decimal(string: "0.1"), packagePrice: 2, currency: "AED"))]
        s.lots = [.init(id: "lot", ingredientID: "food", confidence: .unknown)]
        let now = try DateRules.instant(date: "2026-12-01", time: "08:00", timeZone: s.settings.timeZone)
        let preview = try ShoppingListPlanner.preview(state: s, now: now)
        XCTAssertEqual(preview.needs[0].suggestedPurchase, Decimal(string: "0.3"))
        XCTAssertEqual(preview.needs[0].estimatedPrice, 6); XCTAssertFalse(preview.needs[0].warnings.isEmpty)
        s.ingredients[0].shoppingPreference?.minimumQuantity = Decimal(string: "0.31")
        XCTAssertEqual(try ShoppingListPlanner.preview(state: s, now: now).needs[0].suggestedPurchase, Decimal(string: "0.4"))
        s.ingredients[0].archived = true
        XCTAssertTrue(try ShoppingListPlanner.preview(state: s, now: now).needs.isEmpty)
    }
    func testInvalidShoppingPreferencesRejectRestoreAndPrivatePricesAreOmitted() throws {
        var s = try fixture()
        s.ingredients[0].shoppingPreference = .init(unit: .g, minimumQuantity: 0, packageQuantity: 500, packagePrice: 10, currency: "INR")
        let data = try DocumentExporter.weeklyContext(state: s, from: "2026-12-01", through: "2026-12-07", privacy: .init())
        let context = try CoreJSON.decoder().decode(DocumentEnvelope.self, from: data)
        XCTAssertNil(context.payload.ingredients[0].shoppingPreference?.packagePrice)
        let backup = try DocumentExporter.backup(state: s)
        XCTAssertEqual(try DocumentExporter.restore(data: backup).ingredients[0].shoppingPreference?.packagePrice, 10)
        s.ingredients[0].shoppingPreference?.packageQuantity = 0
        XCTAssertThrowsError(try PlanImporter.validateState(s))
        s.ingredients[0].shoppingPreference?.packageQuantity = 500
        s.ingredients[0].shoppingPreference?.minimumQuantity = -1
        XCTAssertThrowsError(try PlanImporter.validateState(s))
        s.ingredients[0].shoppingPreference?.minimumQuantity = 0
        s.ingredients[0].shoppingPreference?.currency = "invalid"
        XCTAssertThrowsError(try PlanImporter.validateState(s))
    }
    private func fixture() throws -> StoreState {
        var state=StoreState()
        state.ingredients=[.init(id:"food",name:"Food",category:"Protein")]
        state.recipes=[.init(id:"r",name:"Dish",ingredients:[.init(ingredientID:"food",quantity:100)])]
        state.plans=[.init(id:"active",name:"This week",startDate:"2026-12-01",endDate:"2026-12-14"),.init(id:"inactive",name:"Other",startDate:"2026-12-01",endDate:"2026-12-14")]
        state.settings.activePlanID="active"
        state.meals=[.init(id:"m1",planID:"active",recipeID:"r",name:"Lunch",date:"2026-12-01",time:"12:00"),.init(id:"m2",planID:"active",recipeID:"r",name:"Later",date:"2026-12-08",time:"12:00",servings:10),.init(id:"other",planID:"inactive",recipeID:"r",name:"Other",date:"2026-12-02",time:"12:00",servings:20)]
        return state
    }
    func testForecastUsesActivePlanAndSevenCalendarDaysThenReplacesOnlyReviewedRows() throws {
        var state=try fixture()
        state.shopping=[.init(id:"old",ingredientID:"food",name:"Food",quantity:500,store:"Local shop",notes:"Keep note"),.init(id:"duplicate",ingredientID:"food",name:"Food",quantity:50),.init(id:"purchased",ingredientID:"food",name:"Food",quantity:25,purchased:true),.init(id:"manual",name:"Dish soap",quantity:1,unit:.count)]
        let now=try DateRules.instant(date:"2026-12-01",time:"08:00",timeZone:state.settings.timeZone)
        let preview=try ShoppingListPlanner.preview(state:state,now:now)
        XCTAssertEqual(preview.from,"2026-12-01");XCTAssertEqual(preview.through,"2026-12-07")
        XCTAssertEqual(preview.mealCount,1);XCTAssertEqual(preview.needs.first?.shortage,100)
        try ShoppingListPlanner.apply(state:&state,preview:preview)
        XCTAssertEqual(state.shopping.count,3)
        let item=try XCTUnwrap(state.shopping.first{$0.id=="old"})
        XCTAssertEqual(item.quantity,100);XCTAssertEqual(item.store,"Local shop");XCTAssertEqual(item.notes,"Keep note")
        XCTAssertTrue(state.shopping.contains{$0.id=="purchased" && $0.purchased});XCTAssertTrue(state.shopping.contains{$0.id=="manual"})
        let once=state
        try ShoppingListPlanner.apply(state:&state,preview:ShoppingListPlanner.preview(state:state,now:now))
        XCTAssertEqual(state,once)
    }
    func testForecastCountsAssignedContainersAndRejectsStalePreviewWithoutMutation() throws {
        var state=try fixture()
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:100,remainingQuantity:100,confidence:.exact),operationID:"buy")
        try InventoryEngine.prepare(state:&state,batch:.init(id:"batch",name:"Dish",recipeSnapshot:state.recipes[0],actualIngredients:state.recipes[0].ingredients,mealID:"m1"),operationID:"prep")
        let now=try DateRules.instant(date:"2026-12-01",time:"08:00",timeZone:state.settings.timeZone)
        let covered=try ShoppingListPlanner.preview(state:state,now:now)
        XCTAssertTrue(covered.needs.isEmpty)
        state.shopping.append(.init(id:"manual",name:"Paper",quantity:1,unit:.count))
        let before=state
        XCTAssertThrowsError(try ShoppingListPlanner.apply(state:&state,preview:covered));XCTAssertEqual(state,before)
    }
    func testPreparedStockClearsReviewedOldDemandAndArchivedPlansStayExcluded() throws {
        var state=try fixture();state.settings.activePlanID=nil;state.plans[1].archived=true
        state.shopping=[.init(id:"old",ingredientID:"food",name:"Food",quantity:500)]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:100,remainingQuantity:100,confidence:.exact),operationID:"buy")
        try InventoryEngine.prepare(state:&state,batch:.init(id:"batch",name:"Dish",recipeSnapshot:state.recipes[0],actualIngredients:state.recipes[0].ingredients),operationID:"prep")
        let preview=try ShoppingListPlanner.preview(state:state,now:DateRules.instant(date:"2026-12-01",time:"08:00",timeZone:state.settings.timeZone))
        XCTAssertEqual(preview.mealCount,1)
        try ShoppingListPlanner.apply(state:&state,preview:preview)
        XCTAssertTrue(state.shopping.isEmpty);XCTAssertEqual(state.batches[0].remainingPortions,1)
    }
}
