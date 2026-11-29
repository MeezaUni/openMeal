import XCTest
@testable import OpenMealCore

final class BatchAssignmentTests: XCTestCase {
    func testMealCanBeCompletedFromSplitContainersWithoutRewritingItsPreparation() throws {
        var state=StoreState()
        state.ingredients=[.init(id:"food",name:"Food",nutrition:.init(calories:100,protein:20),source:"Synthetic test fixture")]
        let recipe=Recipe(id:"r",name:"Dish",ingredients:[.init(ingredientID:"food",quantity:100)])
        state.recipes=[recipe]
        state.plans=[.init(id:"plan",name:"Week",startDate:"2026-12-01",endDate:"2026-12-07")]
        state.meals=[.init(id:"meal",planID:"plan",recipeID:"r",name:"Lunch",date:"2026-12-01",time:"12:00")]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:500,remainingQuantity:500,confidence:.exact),operationID:"buy")
        let lines=[RecipeIngredient(ingredientID:"food",quantity:100)]
        try InventoryEngine.prepare(state:&state,batch:.init(id:"parent",name:"Lunch",recipeSnapshot:recipe,actualIngredients:lines,originalPortions:1,remainingPortions:1,preparedQuantity:200,remainingQuantity:200,nutrition:try NutritionEngine.estimate(lines,ingredients:state.ingredients),mealID:"meal"),operationID:"prep")
        try InventoryEngine.consume(state:&state,batchID:"parent",portions:Decimal(string:"0.25")!,mealID:"meal",operationID:"eat-parent")
        try InventoryEngine.splitBatchWeight(state:&state,batchID:"parent",containerID:"child",name:"Lunch box",quantity:150,storage:"Refrigerator",operationID:"split")
        XCTAssertEqual(state.meals[0].status,.partiallyConsumed)
        XCTAssertTrue(try PlanningEngine.shoppingNeeds(state:state,meals:state.meals).isEmpty)
        try InventoryEngine.consumeWeight(state:&state,batchID:"child",quantity:150,operationID:"eat-child",mealID:"meal")
        XCTAssertEqual(state.meals[0].batchID,"parent")
        XCTAssertEqual(state.meals[0].status,.consumed)
        XCTAssertEqual(state.consumptions.filter{!$0.reversed}.reduce(Decimal.zero){$0 + $1.nutrition.values.protein!},20)
        XCTAssertEqual(state.lots[0].remainingQuantity,400)
        let completed=state
        try InventoryEngine.consumeWeight(state:&state,batchID:"child",quantity:150,operationID:"eat-child",mealID:"meal")
        XCTAssertEqual(state,completed)
        state=try DocumentExporter.restore(data:DocumentExporter.backup(state:state))
        try InventoryEngine.reverse(state:&state,operationID:"eat-child",reversalID:"undo-child")
        XCTAssertEqual(state.meals[0].status,.partiallyConsumed)
        XCTAssertEqual(state.batches.first{$0.id=="child"}?.remainingQuantity,150)
        XCTAssertEqual(state.meals[0].batchID,"parent")
        let before=state
        state.batches[state.batches.firstIndex{$0.id=="child"}!].recipeSnapshot?.id="unrelated"
        let changed=state
        XCTAssertThrowsError(try InventoryEngine.consume(state:&state,batchID:"child",portions:Decimal(string:"0.75")!,mealID:"meal",operationID:"wrong-recipe"))
        XCTAssertEqual(state,changed)
        state=before
        try InventoryEngine.consumeWeight(state:&state,batchID:"child",quantity:150,operationID:"eat-again",mealID:"meal")
        XCTAssertEqual(state.meals[0].status,.consumed)
    }
    func testPlanCannotRemoveRequirementForAlreadyPreparedFood() throws {
        var state=StoreState();state.ingredients=[.init(id:"food",name:"Food")]
        let recipe=Recipe(id:"r",name:"Dish")
        let plan=MealPlan(id:"week",name:"Week",startDate:"2026-12-01",endDate:"2026-12-07")
        let meal=ScheduledMeal(id:"meal",planID:"week",recipeID:"r",name:"Lunch",date:"2026-12-01",time:"12:00")
        state.recipes=[recipe];state.plans=[plan];state.meals=[meal]
        state.batchRequirements=[.init(id:"req",recipeID:"r",servings:2,mealIDs:["meal"])]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:500,remainingQuantity:500,confidence:.exact),operationID:"buy")
        try InventoryEngine.prepare(state:&state,batch:.init(id:"batch",name:"Prepared",recipeSnapshot:recipe,actualIngredients:[.init(ingredientID:"food",quantity:200)],originalPortions:2,remainingPortions:2,requirementID:"req"),operationID:"prepare")
        var updated=plan;updated.revision=2
        let data=try CoreJSON.encoder().encode(DocumentEnvelope(documentType:.mealPlan,documentID:"week",revision:2,payload:.init(plan:updated,meals:[meal])))
        let before=state
        XCTAssertThrowsError(try PlanImporter.apply(data:data,state:&state))
        XCTAssertEqual(state,before)
    }
    func testFreezeAndDefrostMetadataRemainPartOfReversibleTransfer() throws {
        var state=StoreState();state.ingredients=[.init(id:"food",name:"Food")]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:1000,remainingQuantity:1000,confidence:.exact),operationID:"buy")
        try InventoryEngine.transfer(state:&state,lotID:"lot",batchID:nil,storage:"Freezer",operationID:"freeze",frozenDate:"2026-12-01")
        XCTAssertEqual(state.lots[0].frozenDate,"2026-12-01")
        try InventoryEngine.reverse(state:&state,operationID:"freeze",reversalID:"undo-freeze")
        XCTAssertNil(state.lots[0].frozenDate);XCTAssertEqual(state.lots[0].storage,"Pantry")
        let batch=PreparedBatch(id:"batch",name:"Batch",actualIngredients:[.init(ingredientID:"food",quantity:100)],storage:"Freezer")
        try InventoryEngine.prepare(state:&state,batch:batch,operationID:"prepare")
        try InventoryEngine.transfer(state:&state,lotID:nil,batchID:"batch",storage:"Refrigerator",operationID:"defrost",defrostedDate:"2026-12-02")
        XCTAssertEqual(state.batches[0].defrostedDate,"2026-12-02")
        try InventoryEngine.reverse(state:&state,operationID:"defrost",reversalID:"undo-defrost")
        XCTAssertNil(state.batches[0].defrostedDate);XCTAssertEqual(state.batches[0].storage,"Freezer")
    }
    func testRequirementPreparationIsUniqueAndCanBeRepeatedAfterUndo() throws {
        var state=StoreState()
        state.ingredients=[.init(id:"food",name:"Food")]
        state.recipes=[.init(id:"r",name:"Dish")]
        state.batchRequirements=[.init(id:"req",recipeID:"r",servings:2)]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:500,remainingQuantity:500,confidence:.exact),operationID:"buy")
        let lines=[RecipeIngredient(ingredientID:"food",quantity:200)]
        let first=PreparedBatch(id:"b1",name:"Batch",recipeSnapshot:state.recipes[0],actualIngredients:lines,originalPortions:2,remainingPortions:2,requirementID:"req")
        let second=PreparedBatch(id:"b2",name:"Batch",recipeSnapshot:state.recipes[0],actualIngredients:lines,originalPortions:2,remainingPortions:2,requirementID:"req")
        try InventoryEngine.prepare(state:&state,batch:first,operationID:"prepare-first")
        let before=state
        XCTAssertThrowsError(try InventoryEngine.prepare(state:&state,batch:second,operationID:"prepare-second"))
        XCTAssertEqual(state,before)
        try InventoryEngine.reverse(state:&state,operationID:"prepare-first",reversalID:"undo")
        try InventoryEngine.prepare(state:&state,batch:second,operationID:"prepare-second")
        XCTAssertEqual(state.batches.count,1);XCTAssertEqual(state.batches[0].requirementID,"req")
        XCTAssertEqual(state.lots[0].remainingQuantity,300)
    }
    func testPreparedBatchCanServeAnotherScheduledMealWithoutDeductingRawAgain() throws {
        var state=StoreState()
        state.ingredients=[.init(id:"food",name:"Food")]
        let recipe=Recipe(id:"r",name:"Dish",ingredients:[.init(ingredientID:"food",quantity:100)])
        state.recipes=[recipe]
        state.plans=[.init(id:"plan",name:"Week",startDate:"2026-12-01",endDate:"2026-12-07")]
        state.meals=[.init(id:"m1",planID:"plan",recipeID:"r",name:"Lunch",date:"2026-12-01",time:"12:00"),.init(id:"m2",planID:"plan",recipeID:"r",name:"Dinner",date:"2026-12-02",time:"20:00")]
        try InventoryEngine.purchase(state:&state,lot:.init(id:"lot",ingredientID:"food",originalQuantity:500,remainingQuantity:500,confidence:.exact),operationID:"buy")
        let batch=PreparedBatch(id:"batch",name:"Two meals",recipeSnapshot:recipe,actualIngredients:[.init(ingredientID:"food",quantity:200)],originalPortions:2,remainingPortions:2)
        try InventoryEngine.prepare(state:&state,batch:batch,operationID:"prep")
        for id in ["m1","m2"] {try InventoryEngine.assignBatch(state:&state,batchID:"batch",mealID:id,operationID:"assign-"+id)}
        XCTAssertEqual(state.lots.first?.remainingQuantity,300)
        XCTAssertEqual(state.batches.first?.remainingPortions,2)
        XCTAssertTrue(state.consumptions.isEmpty)
        try InventoryEngine.consume(state:&state,batchID:"batch",portions:1,mealID:"m1",operationID:"eat1")
        XCTAssertEqual(state.meals[0].status,.consumed);XCTAssertEqual(state.meals[1].status,.prepared)
        try InventoryEngine.consume(state:&state,batchID:"batch",portions:1,mealID:"m2",operationID:"eat2")
        XCTAssertEqual(state.meals[1].status,.consumed)
        XCTAssertEqual(state.lots.first?.remainingQuantity,300)
        let restored=try DocumentExporter.restore(data:DocumentExporter.backup(state:state))
        XCTAssertEqual(restored,state)
    }
}
