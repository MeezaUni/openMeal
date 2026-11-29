import Foundation
import XCTest
@testable import OpenMealCore
final class DocumentTests: XCTestCase {
 func doc(_ rev: Int = 1, meals: [ScheduledMeal] = [], ingredients: [IngredientDefinition] = []) throws -> Data {
  try CoreJSON.encoder().encode(DocumentEnvelope(documentType: .mealPlan, documentID: "week", revision: rev, createdAt: Date(timeIntervalSince1970: 0), payload: DocumentPayload(plan: MealPlan(id: "week", revision: rev, name: "Demo", startDate: "2026-12-01", endDate: "2026-12-07"), ingredients: ingredients, meals: meals)))
 }
 func testPreviewAtomicityAndRestartIdempotency() throws {
  var s = StoreState(); let d = try doc()
  XCTAssertEqual(try PlanImporter.preview(data:d,state:s).addedPlans,1); XCTAssertTrue(s.plans.isEmpty)
  _ = try PlanImporter.apply(data:d,state:&s)
  s = try DocumentExporter.restore(data:DocumentExporter.backup(state:s))
  XCTAssertTrue(try PlanImporter.apply(data:d,state:&s).isDuplicate); XCTAssertEqual(s.plans.count,1)
  let before = s
  let bad = ScheduledMeal(id:"bad",planID:"week",recipeID:"missing",name:"Bad",date:"2026-12-01",time:"08:00")
  XCTAssertThrowsError(try PlanImporter.apply(data:doc(2,meals:[bad]),state:&s)); XCTAssertEqual(s,before)
 }
 func testStaleAndReusedRevisionsReject() throws {
  var s = StoreState(); _ = try PlanImporter.apply(data:doc(2),state:&s)
  XCTAssertThrowsError(try PlanImporter.apply(data:doc(),state:&s))
  XCTAssertThrowsError(try PlanImporter.apply(data:doc(2,ingredients:[.init(id:"egg",name:"Egg")]),state:&s))
 }
 func testInvalidDateVersionUnitAndQuantityReject() throws {
  var s = StoreState(); let valid=String(decoding:try doc(),as:UTF8.self)
  for bad in [valid.replacingOccurrences(of:"2026-12-01",with:"2026-02-30"),valid.replacingOccurrences(of:"\"schemaVersion\" : 1",with:"\"schemaVersion\" : 99")] { XCTAssertThrowsError(try PlanImporter.apply(data:Data(bad.utf8),state:&s)) }
  XCTAssertThrowsError(try PlanImporter.apply(data:doc(1,ingredients:[.init(id:"bad",name:"Bad",referenceQuantity:-1)]),state:&s))
  let unit=String(decoding:try doc(1,ingredients:[.init(id:"a",name:"A")]),as:UTF8.self).replacingOccurrences(of:"\"g\"",with:"\"oz\"")
  XCTAssertThrowsError(try PlanImporter.apply(data:Data(unit.utf8),state:&s))
 }
 func testUnknownFieldsImagesAndCollisions() throws {
  var s=StoreState(); var o=try XCTUnwrap(JSONSerialization.jsonObject(with:doc(1,ingredients:[.init(id:"egg",name:"Egg",imageID:"missing-photo")])) as? [String:Any]); o["futureOptional"]="ignored"
  let p=try PlanImporter.apply(data:JSONSerialization.data(withJSONObject:o),state:&s)
  XCTAssertTrue(p.warnings.contains{$0.contains("futureOptional")}); XCTAssertTrue(p.warnings.contains{$0.contains("missing-photo")})
  XCTAssertThrowsError(try PlanImporter.apply(data:doc(2,ingredients:[.init(id:"egg",name:"Different")]),state:&s))
 }
 func testProtectedMealHistory() throws {
  var s=StoreState(); s.ingredients=[.init(id:"egg",name:"Egg")]; s.recipes=[.init(id:"eggs",name:"Eggs")]
  let m=ScheduledMeal(id:"m",planID:"week",recipeID:"eggs",name:"Eggs",date:"2026-12-01",time:"08:00")
  _=try PlanImporter.apply(data:doc(1,meals:[m]),state:&s); s.meals[0].status = .prepared; let before=s
  XCTAssertThrowsError(try PlanImporter.apply(data:doc(2),state:&s)); XCTAssertEqual(s,before)
 }
 func testPrivacyAndBackupSafety() throws {
  var s=StoreState(); s.settings.displayName="Private Person"; s.settings.preferredFoods=["eggs"]
  s.measurements=[.init(id:"w",date:"2026-12-01",kind:"weight",value:80,unit:"kg")]
  s.events=[.init(id:"gym",title:"Secret Gym",type:"gym",date:"2026-12-01",startTime:"09:30",endTime:"10:30")]
  let d=try DocumentExporter.weeklyContext(state:s,from:"2026-12-01",through:"2026-12-07",privacy:ExportPrivacy()); let t=String(decoding:d,as:UTF8.self)
  XCTAssertFalse(t.contains("Private Person")); XCTAssertFalse(t.contains("Secret Gym")); XCTAssertFalse(t.contains("\"weight\"")); XCTAssertTrue(t.contains("eggs")); XCTAssertThrowsError(try DocumentExporter.restore(data:d))
  s.images=[.init(id:"photo",fileName:"../secret.jpg",byteCount:2)]; XCTAssertThrowsError(try DocumentExporter.backup(state:s))
  s.images=[]; s.ingredients=[.init(id:"same",name:"A"),.init(id:"same",name:"B")]; XCTAssertThrowsError(try DocumentExporter.backup(state:s))
 }
}

extension DocumentTests {
 func testPreviewScalesNutritionForMealsUsingExistingRecipesWithoutChangingState() throws {
  var state=StoreState();state.ingredients=[.init(id:"food",name:"Food",nutrition:.init(calories:100,protein:23),source:"Synthetic test fixture")]
  state.recipes=[.init(id:"r",name:"Recipe",servings:2,ingredients:[.init(ingredientID:"food",quantity:200)])]
  let plan=MealPlan(id:"p",name:"Plan",startDate:"2026-12-01",endDate:"2026-12-07")
  let meal=ScheduledMeal(id:"m",planID:"p",recipeID:"r",name:"Meal",date:"2026-12-01",time:"12:00",servings:3)
  let data=try CoreJSON.encoder().encode(DocumentEnvelope(documentType:.mealPlan,documentID:"d",payload:.init(plan:plan,meals:[meal])))
  let before=state;let preview=try PlanImporter.preview(data:data,state:state)
  XCTAssertEqual(preview.mealNutrition["m"]?.values.protein,69);XCTAssertEqual(preview.mealNutrition["m"]?.values.calories,300)
  XCTAssertNil(preview.mealNutrition["m"]?.values.fat);XCTAssertEqual(state,before)
 }
 func testWeeklySpendingNeverAddsDifferentCurrenciesOrRelabelsAnAmount() throws {
  var state=StoreState();state.ingredients=[.init(id:"food",name:"Food")]
  state.lots=[.init(id:"inr",ingredientID:"food",originalQuantity:100,remainingQuantity:100,confidence:.exact,purchaseDate:"2026-12-01",price:100,currency:"INR"),.init(id:"aed",ingredientID:"food",originalQuantity:100,remainingQuantity:100,confidence:.exact,purchaseDate:"2026-12-02",price:10,currency:"AED")]
  func spending(_ state:StoreState) throws -> Decimal? {
   try CoreJSON.decoder().decode(DocumentEnvelope.self,from:DocumentExporter.weeklyContext(state:state,from:"2026-12-01",through:"2026-12-07",privacy:.init(includeExpenses:true))).payload.context?.grocerySpending
  }
  XCTAssertNil(try spending(state),"INR and AED must not be summed as one currency")
  state.lots.removeFirst()
  XCTAssertNil(try spending(state),"An AED amount must not be labelled with the INR profile currency")
  state.settings.currency="AED"
  XCTAssertEqual(try spending(state),10)
  state.lots[0].price=nil
  XCTAssertNil(try spending(state),"Unknown prices stay unknown")
 }
 func testCookingUIFixturesImportTogetherWithoutInventingPurchases() throws {
  let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("openMealUITests/Fixtures")
  var state=StoreState()
  for name in ["pantry-fixture.json","cooking-fixture.json"] { _=try PlanImporter.apply(data:Data(contentsOf:root.appendingPathComponent(name)),state:&state) }
  XCTAssertEqual(state.ingredients.count,1);XCTAssertEqual(state.recipes.count,1);XCTAssertEqual(state.meals.count,1)
  XCTAssertEqual(state.lots.first?.remainingQuantity,6);XCTAssertTrue(state.transactions.isEmpty);XCTAssertTrue(state.consumptions.isEmpty)
 }
 func testHigherRecipeRevisionUpdatesFutureDefinitionAndPreservesSnapshot() throws {
  var s=StoreState(); let old=Recipe(id:"r",name:"Old"); s.recipes=[old]
  let revised=Recipe(id:"r",revision:2,name:"New")
  let data=try CoreJSON.encoder().encode(DocumentEnvelope(documentType:.recipes,documentID:"recipes",payload:.init(recipes:[revised])))
  let p=try PlanImporter.apply(data:data,state:&s)
  XCTAssertEqual(p.updatedRecipes,1); XCTAssertEqual(s.recipes[0].name,"New")
 }
}

extension DocumentTests {
 func testEveryExampleDecodesAndValidatesWithRealEngine() throws {
  let directory=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("examples")
  let files=try FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil).filter{$0.pathExtension == "json"}
  XCTAssertEqual(files.count,8)
  for file in files {
   let data=try Data(contentsOf:file)
   do {
    let d=try CoreJSON.decoder().decode(DocumentEnvelope.self,from:data)
    switch d.documentType {
    case .backup: _=try DocumentExporter.restore(data:data)
    case .weeklyContext: XCTAssertEqual(d.payload.context?.from,"2026-12-01")
    default: var s=StoreState(); _=try PlanImporter.apply(data:data,state:&s); XCTAssertTrue(try PlanImporter.preview(data:data,state:s).isDuplicate)
    }
   } catch { XCTFail("\(file.lastPathComponent): \(error)") }
  }
 }
}

extension DocumentTests {
 func testPlanCannotFabricatePreparedFoodOrAccountingHistory() throws {
  var s=StoreState(); s.recipes=[.init(id:"r",name:"R")]
  let fake=ScheduledMeal(id:"m",planID:"week",recipeID:"r",name:"Fake",date:"2026-12-01",time:"08:00",status:.consumed)
  XCTAssertThrowsError(try PlanImporter.apply(data:doc(1,meals:[fake]),state:&s))
  XCTAssertTrue(s.plans.isEmpty)
 }
 func testBatchRequirementsPersistAcrossBackup() throws {
  var s=StoreState(); s.recipes=[.init(id:"r",name:"R")]
  let m=ScheduledMeal(id:"m",planID:"week",recipeID:"r",name:"R",date:"2026-12-01",time:"08:00")
  var envelope=try CoreJSON.decoder().decode(DocumentEnvelope.self,from:doc(1,meals:[m]))
  envelope.payload.batchRequirements=[.init(id:"req",recipeID:"r",servings:2,mealIDs:["m"])]
  _=try PlanImporter.apply(data:CoreJSON.encoder().encode(envelope),state:&s)
  XCTAssertEqual(s.batchRequirements.count,1)
  XCTAssertEqual(try DocumentExporter.restore(data:DocumentExporter.backup(state:s)).batchRequirements.first?.servings,2)
 }
}

extension DocumentTests {
 func testRequiredTypedPayloadAndMalformedArrayReject() throws {
  for payload in ["{}", "{\"ingredients\":null}"] {
   let text="{\"schemaVersion\":1,\"documentType\":\"ingredientCatalogue\",\"documentID\":\"catalogue\",\"revision\":1,\"createdAt\":\"2026-11-29T00:00:00Z\",\"compatibility\":{\"minimumReaderVersion\":1},\"payload\":"+payload+"}"
   XCTAssertThrowsError(try PlanImporter.preview(data:Data(text.utf8),state:StoreState()))
  }
 }
}

extension DocumentTests {
 func testContextExpenseSelectionStillExcludesFreeTextNotesAndUnknownSpending() throws {
  var s=StoreState(); s.ingredients=[.init(id:"a",name:"A")]
  try InventoryEngine.purchase(state:&s,lot:.init(id:"lot",ingredientID:"a",originalQuantity:1,remainingQuantity:1,unit:.g,confidence:.exact),operationID:"purchase")
  s.transactions[0].reason="Private transaction note"
  let data=try DocumentExporter.weeklyContext(state:s,from:"2026-01-01",through:"2026-12-31",privacy:.init(includeExpenses:true))
  XCTAssertFalse(String(decoding:data,as:UTF8.self).contains("Private transaction note"))
  XCTAssertNil(try CoreJSON.decoder().decode(DocumentEnvelope.self,from:data).payload.context?.grocerySpending)
 }
}

extension DocumentTests {
 func testReversedConsumptionSnapshotMayReferenceReversedPurchaseLot() throws {
  var s=StoreState(); s.ingredients=[.init(id:"a",name:"A")]
  try InventoryEngine.purchase(state:&s,lot:.init(id:"lot",ingredientID:"a",originalQuantity:10,remainingQuantity:10,confidence:.exact),operationID:"buy")
  let line=RecipeIngredient(id:"line",ingredientID:"a",quantity:2,lotID:"lot")
  try InventoryEngine.prepare(state:&s,batch:.init(id:"batch",name:"Batch",actualIngredients:[line]),operationID:"prep")
  try InventoryEngine.consume(state:&s,batchID:"batch",portions:1,mealID:nil,operationID:"eat")
  try InventoryEngine.reverse(state:&s,operationID:"eat",reversalID:"undo-eat")
  try InventoryEngine.reverse(state:&s,operationID:"prep",reversalID:"undo-prep")
  try InventoryEngine.reverse(state:&s,operationID:"buy",reversalID:"undo-buy")
  XCTAssertTrue(s.lots.isEmpty); XCTAssertTrue(s.consumptions[0].reversed)
  let restored=try DocumentExporter.restore(data:DocumentExporter.backup(state:s))
  XCTAssertEqual(restored.consumptions[0].ingredientsSnapshot.first?.lotID,"lot")
 }
}

extension DocumentTests {
 func testHistoricalSnapshotsDoNotDependOnLaterConversionEdits() throws {
  var s=StoreState(); s.ingredients=[.init(id:"a",name:"A",densityGramsPerML:1)]
  try InventoryEngine.purchase(state:&s,lot:.init(id:"lot",ingredientID:"a",originalQuantity:200,remainingQuantity:200,confidence:.exact),operationID:"buy")
  let line=RecipeIngredient(id:"line",ingredientID:"a",quantity:100,unit:.ml)
  try InventoryEngine.prepare(state:&s,batch:.init(id:"batch",name:"Batch",actualIngredients:[line]),operationID:"prep")
  try InventoryEngine.consume(state:&s,batchID:"batch",portions:1,mealID:nil,operationID:"eat")
  s.ingredients[0].densityGramsPerML=nil
  let restored=try DocumentExporter.restore(data:DocumentExporter.backup(state:s))
  XCTAssertEqual(restored.consumptions[0].ingredientsSnapshot[0].quantity,100)
  XCTAssertEqual(restored.consumptions[0].ingredientsSnapshot[0].unit,.ml)
 }
}

extension DocumentTests {
 func testContextExcludesUndoneWasteAndPreservesBackupLedger() throws {
  var s=StoreState(); s.ingredients=[.init(id:"a",name:"A")]
  try InventoryEngine.purchase(state:&s,lot:.init(id:"lot",ingredientID:"a",originalQuantity:200,remainingQuantity:200,confidence:.exact),operationID:"buy")
  try InventoryEngine.waste(state:&s,batchID:nil,lotID:"lot",quantity:20,unit:.g,operationID:"undone-waste")
  try InventoryEngine.reverse(state:&s,operationID:"undone-waste",reversalID:"undo-waste")
  try InventoryEngine.waste(state:&s,batchID:nil,lotID:"lot",quantity:10,unit:.g,operationID:"active-waste")
  let exported=try DocumentExporter.weeklyContext(state:s,from:"2026-01-01",through:"2026-12-31",privacy:.init())
  let context=try XCTUnwrap(CoreJSON.decoder().decode(DocumentEnvelope.self,from:exported).payload.context)
  XCTAssertEqual(context.waste.map(\.operationID),["active-waste"])
  let restored=try DocumentExporter.restore(data:DocumentExporter.backup(state:s))
  XCTAssertTrue(restored.transactions.contains{$0.operationID == "undone-waste"})
  XCTAssertTrue(restored.transactions.contains{$0.operationID == "undo-waste"})
  XCTAssertEqual(restored.lots[0].remainingQuantity,190)
 }
 func testContextExcludesUndonePurchaseAndPreservesBackupLedger() throws {
  var s=StoreState(); s.ingredients=[.init(id:"a",name:"A")]
  try InventoryEngine.purchase(state:&s,lot:.init(id:"undone-lot",ingredientID:"a",originalQuantity:100,remainingQuantity:100,confidence:.exact,purchaseDate:"2026-11-29",price:30),operationID:"undone-buy")
  try InventoryEngine.reverse(state:&s,operationID:"undone-buy",reversalID:"undo-buy")
  try InventoryEngine.purchase(state:&s,lot:.init(id:"active-lot",ingredientID:"a",originalQuantity:100,remainingQuantity:100,confidence:.exact,purchaseDate:"2026-11-29",price:20),operationID:"active-buy")
  let exported=try DocumentExporter.weeklyContext(state:s,from:"2026-01-01",through:"2026-12-31",privacy:.init(includeExpenses:true))
  let context=try XCTUnwrap(CoreJSON.decoder().decode(DocumentEnvelope.self,from:exported).payload.context)
  XCTAssertEqual(context.purchases.map(\.operationID),["active-buy"])
  XCTAssertEqual(context.grocerySpending,20)
  let restored=try DocumentExporter.restore(data:DocumentExporter.backup(state:s))
  XCTAssertTrue(restored.transactions.contains{$0.operationID == "undone-buy"})
  XCTAssertTrue(restored.transactions.contains{$0.operationID == "undo-buy"})
 }
 func testPlanTargetsRequireUniqueDatesAndOneDefaultPerPlan() throws {
  var s=StoreState()
  var plan=MealPlan(id:"p",name:"Week",startDate:"2026-12-01",endDate:"2026-12-07",targets:[.init(date:"2026-12-01",values:.init(calories:2000)),.init(date:"2026-12-01",values:.init(calories:1800))])
  s.plans=[plan]
  XCTAssertThrowsError(try PlanImporter.validateState(s))
  plan.targets=[.init(values:.init(calories:2000)),.init(values:.init(calories:1800))];s.plans=[plan]
  XCTAssertThrowsError(try PlanImporter.validateState(s))
  plan.targets=[.init(values:.init(calories:2000)),.init(date:"2026-12-01",values:.init(calories:1800))];s.plans=[plan]
  XCTAssertNoThrow(try PlanImporter.validateState(s))
  var second=plan;second.id="p2";s.plans.append(second)
  XCTAssertNoThrow(try PlanImporter.validateState(s))
 }
}

extension DocumentTests {
 func testMeasurementsRejectUnsupportedKindUnitPairsBeforeRestore() throws {
  for (kind,unit) in [("weight","lb"),("weight","cm"),("waist","kg"),("neck","cm"),("Weight","kg")] {
   var s=StoreState();s.measurements=[.init(id:"m",date:"2026-12-01",kind:kind,value:80,unit:unit)]
   let data=try CoreJSON.encoder().encode(DocumentEnvelope(documentType:.backup,documentID:"invalid-measurement",payload:.init(state:s)))
   XCTAssertThrowsError(try DocumentExporter.restore(data:data),"Unsupported pair \(kind)/\(unit)")
  }
  var valid=StoreState();valid.measurements=[.init(id:"weight",date:"2026-12-01",kind:"weight",value:80,unit:"kg"),.init(id:"waist",date:"2026-12-01",kind:"waist",value:90,unit:"cm")]
  let restored=try DocumentExporter.restore(data:DocumentExporter.backup(state:valid))
  XCTAssertEqual(restored.measurements,valid.measurements)
 }
}

extension DocumentTests {
 func testCatalogueExportRoundTripsPortablyAndPreservesKnownDefinitions() throws {
  var source=StoreState()
  source.ingredients=[.init(id:"a",name:"A",imageID:"local-photo",nutrition:.init(protein:23),source:"Synthetic test label"),.init(id:"b",name:"B",archived:true)]
  source.images=[.init(id:"local-photo",fileName:"photo.jpg",byteCount:10)]
  let before=source
  let data=try DocumentExporter.ingredientCatalogue(state:source)
  let document=try CoreJSON.decoder().decode(DocumentEnvelope.self,from:data)
  XCTAssertEqual(document.documentType,.ingredientCatalogue);XCTAssertEqual(document.schemaVersion,1)
  XCTAssertEqual(document.payload.ingredients.map(\.id),["a","b"])
  XCTAssertTrue(document.payload.ingredients.allSatisfy{$0.imageID == nil})
  XCTAssertNil(document.payload.state);XCTAssertEqual(source,before)
  var target=StoreState();_=try PlanImporter.apply(data:data,state:&target)
  XCTAssertEqual(target.ingredients.first?.nutrition.protein,23);XCTAssertNil(target.ingredients.last?.nutrition.calories)
  XCTAssertTrue(try PlanImporter.apply(data:data,state:&target).isDuplicate)
  let knownData=try DocumentExporter.ingredientCatalogue(state:target)
  let preview=try PlanImporter.apply(data:knownData,state:&target)
  XCTAssertEqual(preview.addedIngredients,0);XCTAssertEqual(target.ingredients.count,2)
 }
 func testPantryExportIsBaselineStockWithoutInventedPurchaseHistory() throws {
  var source=StoreState();source.ingredients=[.init(id:"a",name:"A",imageID:"local-photo"),.init(id:"unrelated",name:"Unrelated")]
  try InventoryEngine.purchase(state:&source,lot:.init(id:"lot",ingredientID:"a",originalQuantity:100,remainingQuantity:100,confidence:.exact),operationID:"buy")
  try InventoryEngine.waste(state:&source,batchID:nil,lotID:"lot",quantity:25,unit:.g,operationID:"waste")
  source.lots.append(.init(id:"unknown",ingredientID:"a",confidence:.unknown,notes:"Measure before use"))
  let data=try DocumentExporter.pantry(state:source)
  let document=try CoreJSON.decoder().decode(DocumentEnvelope.self,from:data)
  XCTAssertEqual(document.documentType,.pantry);XCTAssertEqual(document.payload.ingredients.map(\.id),["a"])
  XCTAssertNil(document.payload.ingredients[0].imageID);XCTAssertNil(document.payload.state)
  var target=StoreState();_=try PlanImporter.apply(data:data,state:&target)
  XCTAssertEqual(target.lots.first?.originalQuantity,100);XCTAssertEqual(target.lots.first?.remainingQuantity,75)
  XCTAssertEqual(target.lots.last?.confidence,.unknown);XCTAssertNil(target.lots.last?.remainingQuantity)
  XCTAssertNil(target.lots.first?.purchaseDate);XCTAssertTrue(target.transactions.isEmpty);XCTAssertTrue(target.receipts.isEmpty)
  let quantities=target.lots
  _=try PlanImporter.apply(data:DocumentExporter.pantry(state:target),state:&target)
  XCTAssertEqual(target.lots,quantities);XCTAssertEqual(target.ingredients.count,1)
 }
 func testRecipeExportClearsLocalPhotoAndLotBindingsForEmptyOrKnownTarget() throws {
  var source=StoreState();source.ingredients=[.init(id:"a",name:"A",imageID:"ingredient-photo"),.init(id:"unused",name:"Unused")]
  source.lots=[.init(id:"source-lot",ingredientID:"a",originalQuantity:100,remainingQuantity:100,confidence:.exact)]
  source.recipes=[.init(id:"r",revision:3,name:"R",imageID:"recipe-photo",ingredients:[.init(id:"line",ingredientID:"a",quantity:25,lotID:"source-lot")],steps:[.init(id:"step",text:"Measure and cook.")])]
  let before=source;let data=try DocumentExporter.recipes(state:source)
  let document=try CoreJSON.decoder().decode(DocumentEnvelope.self,from:data)
  XCTAssertEqual(document.documentType,.recipes);XCTAssertEqual(document.payload.ingredients.map(\.id),["a"])
  XCTAssertNil(document.payload.ingredients[0].imageID);XCTAssertNil(document.payload.recipes[0].imageID);XCTAssertNil(document.payload.recipes[0].ingredients[0].lotID)
  XCTAssertEqual(document.payload.recipes[0].revision,3);XCTAssertEqual(source,before)
  var target=StoreState();_=try PlanImporter.apply(data:data,state:&target)
  XCTAssertTrue(target.lots.isEmpty);XCTAssertEqual(target.recipes[0].ingredients[0].quantity,25)
  let known=try PlanImporter.apply(data:DocumentExporter.recipes(state:target),state:&target)
  XCTAssertEqual(known.addedIngredients,0);XCTAssertEqual(known.addedRecipes,0);XCTAssertEqual(target.recipes.count,1)
 }
}
