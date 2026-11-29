import XCTest
@testable import OpenMealCore

final class EndToEndTests: XCTestCase {
    func testPurchasePreparePartialConsumptionWasteRevisionContextAndBackup() throws {
        // Synthetic arithmetic fixtures, never user nutrition data or a dietary prescription.
        var s=StoreState()
        let chicken=IngredientDefinition(id:"chicken",name:"Chicken",nutrition:.init(calories:100,protein:23,carbohydrates:0,fat:1),source:"Synthetic test fixture")
        let curd=IngredientDefinition(id:"curd",name:"Curd",nutrition:.init(calories:100,protein:5,carbohydrates:5,fat:5),source:"Synthetic test fixture")
        s.ingredients=[chicken,curd]
        let lines=[RecipeIngredient(id:"chicken-line",ingredientID:"chicken",quantity:1000),RecipeIngredient(id:"curd-line",ingredientID:"curd",quantity:200)]
        let recipe=Recipe(id:"tandoori",name:"Demo marinade",servings:5,ingredients:lines,steps:[RecipeStep(text:"Follow your validated cooking method.")])
        let plan=MealPlan(id:"week",name:"Demo week",startDate:"2026-12-01",endDate:"2026-12-07")
        let meal=ScheduledMeal(id:"meal",planID:"week",recipeID:recipe.id,name:"Demo dinner",date:"2026-12-01",time:"20:00",servings:Decimal(string:"2.5")!)
        let document=DocumentEnvelope(documentType:.mealPlan,documentID:"week-document",payload:.init(plan:plan,recipes:[recipe],meals:[meal]))
        let data=try CoreJSON.encoder().encode(document)
        XCTAssertEqual(try PlanImporter.preview(data:data,state:s).shortages.count,2)
        XCTAssertTrue(s.plans.isEmpty); XCTAssertTrue(s.transactions.isEmpty)
        _=try PlanImporter.apply(data:data,state:&s)
        XCTAssertTrue(s.transactions.isEmpty)
        let stockChicken=InventoryLot(id:"chicken-lot",ingredientID:chicken.id,originalQuantity:1000,remainingQuantity:1000,confidence:.exact)
        let stockCurd=InventoryLot(id:"curd-lot",ingredientID:curd.id,originalQuantity:250,remainingQuantity:250,confidence:.exact)
        try InventoryEngine.purchase(state:&s,lot:stockChicken,operationID:"purchase-chicken")
        try InventoryEngine.purchase(state:&s,lot:stockChicken,operationID:"purchase-chicken")
        try InventoryEngine.purchase(state:&s,lot:stockCurd,operationID:"purchase-curd")
        XCTAssertEqual(s.lots.count,2)
        let batch=PreparedBatch(id:"batch",name:"Prepared demo",recipeSnapshot:recipe,actualIngredients:lines,originalPortions:5,remainingPortions:5,preparedQuantity:900,remainingQuantity:900,mealID:meal.id)
        try InventoryEngine.prepare(state:&s,batch:batch,operationID:"prepare")
        try InventoryEngine.prepare(state:&s,batch:batch,operationID:"prepare")
        XCTAssertEqual(s.lots.first{$0.id=="chicken-lot"}?.remainingQuantity,0)
        XCTAssertEqual(s.lots.first{$0.id=="curd-lot"}?.remainingQuantity,50)
        XCTAssertTrue(s.consumptions.isEmpty)
        try InventoryEngine.consume(state:&s,batchID:batch.id,portions:Decimal(string:"1.5")!,mealID:meal.id,operationID:"eat-first")
        XCTAssertEqual(s.meals.first?.status,.partiallyConsumed)
        XCTAssertEqual(s.consumptions.first?.nutrition.values.calories,360)
        try InventoryEngine.consumeWeight(state:&s,batchID:batch.id,quantity:180,operationID:"eat-rest",mealID:meal.id)
        XCTAssertEqual(s.meals.first?.status,.consumed)
        XCTAssertEqual(s.batches.first?.remainingPortions,Decimal(string:"2.5"))
        XCTAssertEqual(s.batches.first?.remainingQuantity,450)
        try InventoryEngine.waste(state:&s,batchID:batch.id,lotID:nil,quantity:90,unit:.g,operationID:"waste")
        XCTAssertEqual(s.batches.first?.remainingPortions,2)
        XCTAssertEqual(s.batches.first?.remainingQuantity,360)
        try InventoryEngine.reconcile(state:&s,lotID:"curd-lot",actualQuantity:40,reason:"Measured",operationID:"reconcile")
        let history=s.consumptions, ledger=s.transactions
        var revisedPlan=plan; revisedPlan.revision=2; revisedPlan.name="Updated future week"
        var preparedMeal=meal; preparedMeal.status=s.meals[0].status; preparedMeal.batchID=batch.id
        let revised=DocumentEnvelope(documentType:.mealPlan,documentID:"week-document",revision:2,payload:.init(plan:revisedPlan,recipes:[recipe],meals:[preparedMeal]))
        let updated=try CoreJSON.encoder().encode(revised)
        _=try PlanImporter.apply(data:updated,state:&s)
        XCTAssertEqual(s.consumptions,history); XCTAssertEqual(s.transactions,ledger)
        let context=try DocumentExporter.weeklyContext(state:s,from:"2026-12-01",through:"2026-12-07",privacy:.init())
        XCTAssertTrue(String(decoding:context,as:UTF8.self).contains("weeklyContext"))
        let backup=try DocumentExporter.backup(state:s)
        var restored=try DocumentExporter.restore(data:backup)
        XCTAssertEqual(restored,s)
        let receiptCount=restored.receipts.count
        try InventoryEngine.consume(state:&restored,batchID:batch.id,portions:Decimal(string:"1.5")!,mealID:meal.id,operationID:"eat-first")
        XCTAssertEqual(restored.receipts.count,receiptCount)
        XCTAssertEqual(restored,s)
        XCTAssertTrue(try PlanImporter.apply(data:updated,state:&restored).isDuplicate)
        let unchanged=restored
        XCTAssertThrowsError(try InventoryEngine.consume(state:&restored,batchID:batch.id,portions:100,mealID:nil,operationID:"overdraw"))
        XCTAssertEqual(restored,unchanged)
    }
}
