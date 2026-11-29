import XCTest
@testable import OpenMealCore

final class ShoppingListTests: XCTestCase {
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
