import Foundation

public enum DocumentType: String, Codable, CaseIterable, Sendable { case mealPlan, ingredientCatalogue, pantry, recipes, weeklyContext, backup, events }
public struct DocumentCompatibility: Codable, Equatable, Sendable {
 public var minimumReaderVersion: Int
 public init(minimumReaderVersion: Int = 1) { self.minimumReaderVersion = minimumReaderVersion }
}
public struct BatchRequirement: Codable, Equatable, Identifiable, Sendable {
 public var id: String; public var recipeID: String; public var servings: Decimal; public var mealIDs: [String]; public var notes: String?
 public init(id: String, recipeID: String, servings: Decimal, mealIDs: [String] = [], notes: String? = nil) { self.id=id; self.recipeID=recipeID; self.servings=servings; self.mealIDs=mealIDs; self.notes=notes }
}
public struct ExportPrivacy: Codable, Equatable, Sendable {
 public var includeWeight: Bool; public var includeWaist: Bool; public var includeExpenses: Bool; public var includeActivity: Bool; public var includeProfile: Bool; public var includeNotes: Bool
 public init(includeWeight: Bool = false, includeWaist: Bool = false, includeExpenses: Bool = false, includeActivity: Bool = false, includeProfile: Bool = false, includeNotes: Bool = false) { self.includeWeight=includeWeight; self.includeWaist=includeWaist; self.includeExpenses=includeExpenses; self.includeActivity=includeActivity; self.includeProfile=includeProfile; self.includeNotes=includeNotes }
}
public struct WeeklyContext: Codable, Equatable, Sendable {
 public var from: String; public var through: String; public var privacy: ExportPrivacy; public var settings: ApplicationSettings; public var batches: [PreparedBatch]; public var consumptions: [ConsumptionLog]; public var measurements: [BodyMeasurement]; public var waste: [InventoryTransaction]; public var purchases: [InventoryTransaction]; public var plans: [MealPlan]; public var nutritionSummary: NutritionEstimate; public var grocerySpending: Decimal?
}
public struct DocumentPayload: Codable, Equatable, Sendable {
 public var plan: MealPlan?; public var ingredients: [IngredientDefinition]; public var lots: [InventoryLot]; public var recipes: [Recipe]; public var meals: [ScheduledMeal]; public var events: [ScheduleEvent]; public var tasks: [PreparationTask]; public var shopping: [ShoppingListItem]; public var batchRequirements: [BatchRequirement]; public var context: WeeklyContext?; public var state: StoreState?
 public init(plan: MealPlan? = nil, ingredients: [IngredientDefinition] = [], lots: [InventoryLot] = [], recipes: [Recipe] = [], meals: [ScheduledMeal] = [], events: [ScheduleEvent] = [], tasks: [PreparationTask] = [], shopping: [ShoppingListItem] = [], batchRequirements: [BatchRequirement] = [], context: WeeklyContext? = nil, state: StoreState? = nil) { self.plan=plan; self.ingredients=ingredients; self.lots=lots; self.recipes=recipes; self.meals=meals; self.events=events; self.tasks=tasks; self.shopping=shopping; self.batchRequirements=batchRequirements; self.context=context; self.state=state }
 enum CodingKeys: String, CodingKey { case plan, ingredients, lots, recipes, meals, events, tasks, shopping, batchRequirements, context, state }
 public init(from decoder: Decoder) throws {
  let c=try decoder.container(keyedBy:CodingKeys.self)
  plan=try c.decodeIfPresent(MealPlan.self,forKey:.plan); ingredients=try c.decodeIfPresent([IngredientDefinition].self,forKey:.ingredients) ?? []; lots=try c.decodeIfPresent([InventoryLot].self,forKey:.lots) ?? []; recipes=try c.decodeIfPresent([Recipe].self,forKey:.recipes) ?? []; meals=try c.decodeIfPresent([ScheduledMeal].self,forKey:.meals) ?? []; events=try c.decodeIfPresent([ScheduleEvent].self,forKey:.events) ?? []; tasks=try c.decodeIfPresent([PreparationTask].self,forKey:.tasks) ?? []; shopping=try c.decodeIfPresent([ShoppingListItem].self,forKey:.shopping) ?? []; batchRequirements=try c.decodeIfPresent([BatchRequirement].self,forKey:.batchRequirements) ?? []; context=try c.decodeIfPresent(WeeklyContext.self,forKey:.context); state=try c.decodeIfPresent(StoreState.self,forKey:.state)
 }
}
public struct DocumentEnvelope: Codable, Equatable, Sendable {
 public var schemaVersion: Int; public var documentType: DocumentType; public var documentID: String; public var revision: Int; public var createdAt: Date; public var source: String?; public var compatibility: DocumentCompatibility; public var payload: DocumentPayload
 public init(schemaVersion: Int = 1, documentType: DocumentType, documentID: String, revision: Int = 1, createdAt: Date = .now, source: String? = nil, compatibility: DocumentCompatibility = .init(), payload: DocumentPayload) { self.schemaVersion=schemaVersion; self.documentType=documentType; self.documentID=documentID; self.revision=revision; self.createdAt=createdAt; self.source=source; self.compatibility=compatibility; self.payload=payload }
}
public struct ImportPreview: Codable, Equatable, Sendable {
 public var documentID: String; public var documentType: DocumentType; public var revision: Int; public var isDuplicate: Bool = false
 public var addedPlans=0; public var updatedPlans=0; public var addedIngredients=0; public var updatedIngredients=0; public var addedRecipes=0; public var updatedRecipes=0; public var mealChanges=0; public var scheduleChanges=0
 public var warnings: [String] = []; public var errors: [String] = []; public var historicalImpact: [String] = []; public var nutrition: [String:NutritionEstimate] = [:]; public var shortages: [ShoppingNeed] = []
 public var mealNutrition: [String:NutritionEstimate] = [:]
}

public enum PlanImporter {
 public static let maximumDocumentBytes=20 * 1024 * 1024
 public static func preview(data: Data, state: StoreState) throws -> ImportPreview { try candidate(data:data,state:state).1 }
 @discardableResult public static func apply(data: Data, state: inout StoreState) throws -> ImportPreview { let result=try candidate(data:data,state:state); state=result.0; return result.1 }
 static func decode(_ data: Data) throws -> DocumentEnvelope {
  guard data.count <= maximumDocumentBytes else { throw DomainError("Document exceeds 20 MiB limit") }
  let d=try CoreJSON.decoder().decode(DocumentEnvelope.self,from:data)
  guard d.schemaVersion == 1, d.compatibility.minimumReaderVersion == 1 else { throw DomainError("Unsupported schema or minimum reader version") }
  try id(d.documentID); guard d.revision > 0, d.revision <= 1_000_000 else { throw DomainError("Invalid document revision") }
  guard let object=try JSONSerialization.jsonObject(with:data) as? [String:Any], let payload=object["payload"] as? [String:Any] else { throw DomainError("Payload must be an object") }
  let required: String
  switch d.documentType {
  case .mealPlan: required="plan"
  case .ingredientCatalogue: required="ingredients"
  case .pantry: required="lots"
  case .recipes: required="recipes"
  case .events: required="events"
  case .weeklyContext: required="context"
  case .backup: required="state"
  }
  guard let requiredValue=payload[required], !(requiredValue is NSNull) else { throw DomainError("\(d.documentType.rawValue) requires payload.\(required)") }
  for key in ["ingredients","lots","recipes","meals","events","tasks","shopping","batchRequirements"] {
   if let value=payload[key], !(value is [Any]) { throw DomainError("payload.\(key) must be an array when supplied") }
  }
  return d
 }
 static func candidate(data: Data, state: StoreState) throws -> (StoreState,ImportPreview) {
  let d=try decode(data); guard d.documentType != .backup, d.documentType != .weeklyContext else { throw DomainError("Context is read-only; use replace restore for backups") }
  // Compare decoded canonical content, including unknown fields, rather than process-randomized Hasher.
  let object=try JSONSerialization.jsonObject(with:data); let canonical=try JSONSerialization.data(withJSONObject:object,options:[.sortedKeys,.fragmentsAllowed])
  // Preserve Decimal precision in known fields independently of NSNumber JSON parsing.
  let decodedCanonical=try CoreJSON.encoder().encode(d)
  let fingerprint=decodedCanonical.base64EncodedString()+":"+canonical.base64EncodedString()
  var preview=ImportPreview(documentID:d.documentID,documentType:d.documentType,revision:d.revision)
  let encoded=try JSONSerialization.jsonObject(with:CoreJSON.encoder().encode(d))
  preview.warnings=unknownFields(object,known:encoded,path:"$")
  if let previous=state.imports.first(where:{$0.id == d.documentID}) {
   guard previous.documentType == d.documentType.rawValue else { throw DomainError("Document ID already belongs to another type") }
   guard d.revision >= previous.revision else { throw DomainError("Stale document revision") }
   if d.revision == previous.revision {
    guard previous.fingerprint == fingerprint else { throw DomainError("Revision reused with different content") }
    preview.isDuplicate=true; return (state,preview)
   }
  }
  var next=state; let p=d.payload
  guard p.context == nil, p.state == nil else { throw DomainError("Unexpected context or backup payload") }
  let allowed: Set<String>
  switch d.documentType {
  case .mealPlan: allowed=["plan","ingredients","recipes","meals","events","tasks","shopping","batchRequirements"]
  case .ingredientCatalogue: allowed=["ingredients"]
  case .pantry: allowed=["ingredients","lots"]
  case .recipes: allowed=["ingredients","recipes"]
  case .events: allowed=["events"]
  default: allowed=[]
  }
  let content: [(String,Bool)]=[("plan",p.plan != nil),("ingredients",!p.ingredients.isEmpty),("lots",!p.lots.isEmpty),("recipes",!p.recipes.isEmpty),("meals",!p.meals.isEmpty),("events",!p.events.isEmpty),("tasks",!p.tasks.isEmpty),("shopping",!p.shopping.isEmpty),("batchRequirements",!p.batchRequirements.isEmpty)]
  for (key,present) in content where present && !allowed.contains(key) { throw DomainError("Unexpected payload field \(key) for \(d.documentType.rawValue)") }
  try unique(p.ingredients); try unique(p.recipes); try unique(p.meals); try unique(p.events); try unique(p.tasks); try unique(p.lots); try unique(p.shopping); try unique(p.batchRequirements)
  for value in p.ingredients {
   if let old=next.ingredients.first(where:{$0.id == value.id}) { guard old == value else { throw DomainError("Ingredient ID collision \(value.id); use a new ID or an explicit local edit") } }
   else { next.ingredients.append(value); preview.addedIngredients += 1 }
  }
  for value in p.recipes {
   if let index=next.recipes.firstIndex(where:{$0.id == value.id}) {
    let old=next.recipes[index]
    if old != value {
     guard value.revision > old.revision else { throw DomainError("Stale or reused recipe revision \(value.id)") }
     for meal in next.meals where meal.recipeID == value.id && protected(meal,state:next) {
      let savedBatch=next.batches.contains { $0.mealID == meal.id && $0.recipeSnapshot?.id == old.id }
      let savedConsumption=next.consumptions.contains { $0.mealID == meal.id && !$0.ingredientsSnapshot.isEmpty }
      guard savedBatch || savedConsumption else { throw DomainError("Recipe update would rewrite protected meal \(meal.id) without a historical snapshot") }
     }
     next.recipes[index]=value; preview.updatedRecipes += 1
    }
   }
   else { next.recipes.append(value); preview.addedRecipes += 1 }
  }
  for lot in p.lots {
   if let old=next.lots.first(where:{$0.id == lot.id}) { guard old == lot else { throw DomainError("Pantry lot collision; reconcile stock locally") } }
   else { next.lots.append(lot) }
  }
  if d.documentType == .mealPlan {
   guard let plan=p.plan else { throw DomainError("mealPlan requires payload.plan") }
   guard plan.revision == d.revision else { throw DomainError("Plan and document revisions must agree") }
   if let index=next.plans.firstIndex(where:{$0.id == plan.id}) {
    let old=next.plans[index]; guard plan.revision > old.revision else { throw DomainError("Plan ID collision or stale plan revision") }
    let existing=next.meals.filter{$0.planID == plan.id}
    for meal in existing where protected(meal,state:next) {
     guard p.meals.first(where:{$0.id == meal.id}) == meal else { throw DomainError("Prepared or consumed meal \(meal.id) cannot be changed or removed") }
    }
    for task in next.tasks where task.planID == plan.id && task.completed { guard p.tasks.contains(task) else { throw DomainError("Completed preparation task cannot be rewritten") } }
    next.meals.removeAll{$0.planID == plan.id}; next.tasks.removeAll{$0.planID == plan.id}; next.plans[index]=plan; preview.updatedPlans=1
   } else { next.plans.append(plan); preview.addedPlans=1 }
   for meal in p.meals {
    guard meal.planID == plan.id else { throw DomainError("Meal belongs to a different plan") }
    if ![.planned,.skipped,.rescheduled].contains(meal.status) || meal.batchID != nil {
     guard state.meals.first(where:{$0.id == meal.id}) == meal else { throw DomainError("A plan cannot fabricate preparation or consumption history") }
    }
    guard !next.meals.contains(where:{$0.id == meal.id}) else { throw DomainError("Meal ID collision") }; next.meals.append(meal)
   }
   for task in p.tasks { guard task.planID == plan.id else { throw DomainError("Plan task requires the importing plan ID") }; guard !next.tasks.contains(where:{$0.id == task.id}) else { throw DomainError("Task ID collision") }; next.tasks.append(task) }
   preview.mealChanges=p.meals.count; preview.historicalImpact=["Existing inventory ledger, prepared batches, consumption, measurements and Health sync are preserved."]
  }
  for event in p.events {
   if let old=next.events.first(where:{$0.id == event.id}) { guard old == event else { throw DomainError("Event ID collision; edit event locally or use a new ID") } }
   else { next.events.append(event); preview.scheduleChanges += 1 }
  }
  for item in p.shopping { if let old=next.shopping.first(where:{$0.id == item.id}) { guard old == item else { throw DomainError("Shopping ID collision") } } else { next.shopping.append(item) } }
  for batch in p.batchRequirements { try positive(batch.servings); guard next.recipes.contains(where:{$0.id == batch.recipeID}), batch.mealIDs.allSatisfy({ id in p.meals.contains{$0.id == id} }) else { throw DomainError("Invalid batch requirement references") } }
  if let plan=p.plan {
   let related=Set((state.meals.filter{$0.planID == plan.id}+p.meals).map(\.id))
   for requirement in next.batchRequirements where requirement.mealIDs.contains(where:related.contains) {
    if state.batches.contains(where:{$0.requirementID == requirement.id}) || requirement.mealIDs.contains(where:{ id in state.meals.contains{$0.id == id && protected($0,state:state)} }) {
     guard p.batchRequirements.contains(requirement) else { throw DomainError("Prepared meal batch requirements cannot be rewritten") }
    }
   }
   next.batchRequirements.removeAll { $0.mealIDs.contains(where:related.contains) }
   for requirement in p.batchRequirements {
    guard !next.batchRequirements.contains(where:{$0.id == requirement.id}), !requirement.mealIDs.isEmpty else { throw DomainError("Batch requirement needs unique ID and at least one meal") }
    next.batchRequirements.append(requirement)
   }
  }
  try validateState(next)
  for recipe in p.recipes { preview.nutrition[recipe.id]=try NutritionEngine.estimate(recipe.ingredients,ingredients:next.ingredients) }
  var recipeNutrition=preview.nutrition
  for meal in p.meals {
   guard let recipe=next.recipes.first(where:{$0.id == meal.recipeID}) else { throw DomainError("Missing recipe for meal nutrition preview") }
   if recipeNutrition[recipe.id] == nil { recipeNutrition[recipe.id]=try NutritionEngine.estimate(recipe.ingredients,ingredients:next.ingredients) }
   if let estimate=recipeNutrition[recipe.id] { preview.mealNutrition[meal.id]=NutritionEngine.scale(estimate,numerator:meal.servings,denominator:recipe.servings) }
  }
  preview.shortages=try PlanningEngine.shoppingNeeds(state:next,meals:p.meals)
  preview.warnings += missingImages(next)
  next.imports.removeAll{$0.id == d.documentID}; next.imports.append(.init(id:d.documentID,revision:d.revision,fingerprint:fingerprint,documentType:d.documentType.rawValue))
  return (next,preview)
 }
 static func protected(_ m: ScheduledMeal, state: StoreState) -> Bool { [.preparing,.prepared,.partiallyConsumed,.consumed].contains(m.status) || m.batchID != nil || state.consumptions.contains{$0.mealID == m.id} || state.batches.contains{$0.mealID == m.id} || state.transactions.contains{$0.mealID == m.id} }
 static func id(_ value: String) throws { guard value.count <= 128, value.range(of:"^[A-Za-z0-9][A-Za-z0-9._:-]*$",options:.regularExpression) != nil else { throw DomainError("Invalid stable ID: \(value.prefix(128))") } }
 static func unique<T:Identifiable>(_ values:[T]) throws where T.ID == String { guard values.count <= 100_000 else { throw DomainError("Too many records") }; var seen=Set<String>(); for v in values { try id(v.id); guard seen.insert(v.id).inserted else { throw DomainError("Duplicate ID \(v.id)") } } }
 static func positive(_ value:Decimal, zero:Bool=false) throws { guard !value.isNaN, value <= 1_000_000_000, zero ? value >= 0 : value > 0 else { throw DomainError("Quantity outside supported bounds") } }
 static func nutrition(_ n:NutritionValues) throws { for value in [n.calories,n.protein,n.carbohydrates,n.fat,n.fiber,n.sugar,n.sodium].compactMap({$0}) { try positive(value,zero:true) } }
 static func unknownFields(_ raw:Any,known:Any,path:String)->[String] {
  if let raw=raw as? [String:Any],let known=known as? [String:Any] { return raw.keys.sorted().flatMap { key -> [String] in if let k=known[key] { return unknownFields(raw[key]!,known:k,path:path+"."+key) }; if raw[key] is NSNull { return [] }; return ["Unknown optional field \(path).\(key) ignored"] } }
  if let raw=raw as? [Any],let known=known as? [Any] { return zip(raw,known).enumerated().flatMap{ unknownFields($0.element.0,known:$0.element.1,path:path+"[\($0.offset)]") } }
  return []
 }
 static func missingImages(_ state:StoreState)->[String] { let ids=Set(state.images.map(\.id)); return Set(state.ingredients.compactMap(\.imageID)+state.recipes.compactMap(\.imageID)+state.batches.compactMap(\.imageID)).filter{!ids.contains($0)}.sorted().map{"Missing photograph \($0); fallback symbol will be used"} }
 public static func validateState(_ state:StoreState) throws {
  guard state.schemaVersion == 1 else { throw DomainError("Unsupported store schema version") }
  try unique(state.ingredients); try unique(state.lots); try unique(state.recipes); try unique(state.plans); try unique(state.meals); try unique(state.events); try unique(state.tasks); try unique(state.batches); try unique(state.consumptions); try unique(state.transactions); try unique(state.measurements); try unique(state.water); try unique(state.shopping); try unique(state.images); try unique(state.imports); try unique(state.receipts); try unique(state.healthSync); try unique(state.timers); try unique(state.batchRequirements)
  let ingredients=Set(state.ingredients.map(\.id)), recipes=Set(state.recipes.map(\.id)), plans=Set(state.plans.map(\.id)), meals=Set(state.meals.map(\.id)), lots=Set(state.lots.map(\.id)), batches=Set(state.batches.map(\.id))
  func ref(_ id:String?,in ids:Set<String>) throws { if let id { guard ids.contains(id) else { throw DomainError("Missing reference \(id)") } } }
  func date(_ d:String?) throws { if let d { try DateRules.validateDate(d) } }
  for i in state.ingredients { guard !i.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { throw DomainError("Ingredient name required") }; try positive(i.referenceQuantity); try nutrition(i.nutrition); if let v=i.servingWeightGrams { try positive(v) }; if let v=i.densityGramsPerML { try positive(v) }; for (key,v) in i.conversions { try positive(v); let units=key.split(separator:":"); guard units.count == 2, MeasureUnit(rawValue:String(units[0])) != nil, MeasureUnit(rawValue:String(units[1])) != nil else { throw DomainError("Invalid conversion key") } }; if [i.nutrition.calories,i.nutrition.protein,i.nutrition.carbohydrates,i.nutrition.fat,i.nutrition.fiber,i.nutrition.sugar,i.nutrition.sodium].contains(where:{$0 != nil}), i.source?.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty != false { throw DomainError("Known nutrition requires an identifiable source") } }
  func lines(_ lines:[RecipeIngredient], allowedLots:Set<String>? = nil, validateConversion:Bool = true) throws { try unique(lines); for l in lines { try ref(l.ingredientID,in:ingredients); try positive(l.quantity); try ref(l.lotID,in:allowedLots ?? lots); guard validateConversion, let i=state.ingredients.first(where:{$0.id == l.ingredientID}) else { continue }; _=try UnitConverter.convert(l.quantity,from:l.unit,to:i.defaultUnit,ingredient:i) } }
  for i in state.ingredients {
   if let preference=i.shoppingPreference {
    if let minimum=preference.minimumQuantity { try DecimalRules.nonnegative(minimum,"Pantry reserve") }
    if let package=preference.packageQuantity { try positive(package) }
    if let price=preference.packagePrice { try DecimalRules.nonnegative(price,"Package price"); guard preference.packageQuantity != nil else { throw DomainError("Package price needs a package size") } }
    guard preference.currency.range(of:"^[A-Z]{3}$",options:.regularExpression) != nil else { throw DomainError("Shopping currency must be a three-letter code") }
    _ = try UnitConverter.convert(1,from:preference.unit,to:i.defaultUnit,ingredient:i)
   }
  }
  for r in state.recipes { guard r.revision > 0, !r.name.isEmpty else { throw DomainError("Invalid recipe") }; try positive(r.servings); if let q=r.yieldQuantity { try positive(q); guard r.yieldUnit != nil else { throw DomainError("Yield unit required") } }; guard [r.prepMinutes,r.cookMinutes,r.marinateMinutes].allSatisfy({$0 >= 0 && $0 <= 100_800}) else { throw DomainError("Invalid recipe duration") }; try lines(r.ingredients); try unique(r.steps); for step in r.steps { if let t=step.timerSeconds { guard t > 0, t <= 604_800 else { throw DomainError("Invalid timer") } } } }
  for lot in state.lots { try ref(lot.ingredientID,in:ingredients); for d in [lot.purchaseDate,lot.expiryDate,lot.openedDate,lot.frozenDate] { try date(d) }; if let q=lot.originalQuantity { try positive(q,zero:true) }; if let q=lot.remainingQuantity { try positive(q,zero:true) }; if lot.confidence == .unknown { guard lot.remainingQuantity == nil else { throw DomainError("Unknown stock must have no known remaining quantity") } }; if let p=lot.price { try positive(p,zero:true) } }
  for p in state.plans { try date(p.startDate); try date(p.endDate); guard p.startDate <= p.endDate, p.revision > 0, TimeZone(identifier:p.timeZone) != nil else { throw DomainError("Invalid plan range, revision or zone") }; guard Set(p.targets.map(\.date)).count == p.targets.count else { throw DomainError("Plan \(p.id) has duplicate nutrition target dates or multiple default targets") }; for target in p.targets { try date(target.date); try nutrition(target.values); if let v=target.waterML { try positive(v) } } }
  for m in state.meals { try ref(m.planID,in:plans); try ref(m.recipeID,in:recipes); try ref(m.batchID,in:batches); try positive(m.servings); _=try DateRules.instant(date:m.date,time:m.time,timeZone:m.timeZone); if let p=state.plans.first(where:{$0.id == m.planID}) { guard m.date >= p.startDate,m.date <= p.endDate,m.timeZone == p.timeZone else { throw DomainError("Meal outside plan dates or zone") } } }
  for e in state.events { let start=try DateRules.instant(date:e.date,time:e.startTime,timeZone:e.timeZone); let end=try DateRules.instant(date:e.date,time:e.endTime,timeZone:e.timeZone); guard end > start else { throw DomainError("Event end must follow start on the same date") }; if let r=e.reminderMinutes { guard r >= 0, r <= 10080 else { throw DomainError("Invalid reminder") } } }
  for t in state.tasks { try ref(t.planID,in:plans); try ref(t.mealID,in:meals); try ref(t.batchID,in:batches); _=try DateRules.instant(date:t.date,time:t.time,timeZone:t.timeZone) }
  for b in state.batchRequirements { try ref(b.recipeID,in:recipes); try positive(b.servings); guard !b.mealIDs.isEmpty, Set(b.mealIDs).count == b.mealIDs.count else { throw DomainError("Invalid batch requirement meals") }; for mealID in b.mealIDs { try ref(mealID,in:meals) } }
  for b in state.batches { try lines(b.actualIngredients,validateConversion:false); try ref(b.mealID,in:meals); try positive(b.originalPortions); try positive(b.remainingPortions,zero:true); guard b.remainingPortions <= b.originalPortions else { throw DomainError("Batch remaining exceeds original") }; for d in [b.useByDate,b.frozenDate,b.defrostedDate] { try date(d) }; try nutrition(b.nutrition.values) }
  // Inventory validation checks active references and historical reversal references
  // against the durable undo snapshots. Reversed lots/batches need not remain live.
  let historicalLots=lots.union(state.receipts.flatMap { receipt in (receipt.undo?.lotsBefore ?? []) + (receipt.undo?.lotsAfter ?? []) }.map(\.id))
  for c in state.consumptions { try ref(c.mealID,in:meals); try positive(c.portions); if let q=c.quantity { try positive(q); guard c.unit != nil else { throw DomainError("Consumption quantity requires unit") } }; try nutrition(c.nutrition.values); try lines(c.ingredientsSnapshot,allowedLots:c.reversed ? historicalLots : lots,validateConversion:false) }
  for t in state.transactions { try ref(t.ingredientID,in:ingredients); try ref(t.mealID,in:meals); guard !t.quantity.isNaN, abs(t.quantity) <= 1_000_000_000 else { throw DomainError("Invalid ledger quantity") } }
  for m in state.measurements { try date(m.date); try positive(m.value); guard (m.kind == "weight" && m.unit == "kg") || (m.kind == "waist" && m.unit == "cm") else { throw DomainError("Unsupported measurement \(m.kind)/\(m.unit); v1 supports weight/kg and waist/cm") } }; for w in state.water { try positive(w.milliliters) }; for s in state.shopping { try ref(s.ingredientID,in:ingredients); try positive(s.quantity) }
  for image in state.images { try id(image.id); guard image.fileName.count <= 180, !image.fileName.contains("/"), !image.fileName.contains("\\"), !image.fileName.contains(".."), !image.fileName.contains(":"), image.byteCount > 0, image.byteCount <= 20 * 1024 * 1024 else { throw DomainError("Unsafe image manifest") } }
  guard TimeZone(identifier:state.settings.timeZone) != nil else { throw DomainError("Invalid settings time zone") }; try ref(state.settings.activePlanID,in:plans); try nutrition(state.settings.targets.values)
  try InventoryEngine.validate(state)
 }
}

public enum DocumentExporter {
 /// Portable definitions omit device-local image and inventory-lot bindings.
 public static func ingredientCatalogue(state:StoreState) throws -> Data {
  try portable(type:.ingredientCatalogue,payload:.init(ingredients:portableIngredients(state.ingredients)))
 }
 public static func pantry(state:StoreState) throws -> Data {
  let ids=Set(state.lots.map(\.ingredientID))
  return try portable(type:.pantry,payload:.init(ingredients:portableIngredients(state.ingredients.filter{ids.contains($0.id)}),lots:state.lots))
 }
 public static func recipes(state:StoreState) throws -> Data {
  let ids=Set(state.recipes.flatMap(\.ingredients).map(\.ingredientID))
  let recipes=state.recipes.map { recipe in var copy=recipe; copy.imageID=nil; copy.ingredients=copy.ingredients.map { line in var value=line; value.lotID=nil; return value }; return copy }
  return try portable(type:.recipes,payload:.init(ingredients:portableIngredients(state.ingredients.filter{ids.contains($0.id)}),recipes:recipes))
 }
 private static func portableIngredients(_ values:[IngredientDefinition]) -> [IngredientDefinition] { values.map { item in var copy=item; copy.imageID=nil; return copy } }
 private static func portable(type:DocumentType,payload:DocumentPayload) throws -> Data {
  let data=try CoreJSON.encoder().encode(DocumentEnvelope(documentType:type,documentID:UUID().uuidString,source:"openMeal portable export",payload:payload))
  _=try PlanImporter.preview(data:data,state:StoreState())
  return data
 }
 public static func backup(state:StoreState) throws -> Data { try PlanImporter.validateState(state); return try CoreJSON.encoder().encode(DocumentEnvelope(documentType:.backup,documentID:UUID().uuidString,payload:.init(state:state))) }
 public static func restore(data:Data) throws -> StoreState { let d=try PlanImporter.decode(data); guard d.documentType == .backup, let state=d.payload.state else { throw DomainError("Expected full backup document") }; try PlanImporter.validateState(state); return state }
 public static func weeklyContext(state:StoreState,from:String,through:String,privacy:ExportPrivacy) throws -> Data {
  try PlanImporter.validateState(state); try DateRules.validateDate(from); try DateRules.validateDate(through); guard from <= through else { throw DomainError("Invalid context date range") }
  var s=state
  if !privacy.includeNotes {
   for i in s.ingredients.indices { s.ingredients[i].notes=nil }; for i in s.lots.indices { s.lots[i].notes=nil }; for i in s.recipes.indices { s.recipes[i].notes=nil }; for i in s.plans.indices { s.plans[i].notes=nil }; for i in s.meals.indices { s.meals[i].notes=nil }; for i in s.events.indices { s.events[i].notes=nil }; for i in s.tasks.indices { s.tasks[i].notes=nil }; for i in s.batches.indices { s.batches[i].notes=nil }; for i in s.shopping.indices { s.shopping[i].notes=nil }
  }
  s.ingredients=s.ingredients.map { var v=$0; v.imageID=nil; return v }; s.recipes=s.recipes.map { var v=$0; v.imageID=nil; return v }; s.batches=s.batches.map { var v=$0; v.imageID=nil; if var r=v.recipeSnapshot { r.imageID=nil; if !privacy.includeNotes {r.notes=nil}; v.recipeSnapshot=r }; return v }
  if !privacy.includeProfile { s.settings.displayName=""; s.settings.age=nil; s.settings.heightCM=nil }
  if !privacy.includeExpenses { for i in s.lots.indices { s.lots[i].price=nil }; for i in s.ingredients.indices { s.ingredients[i].shoppingPreference?.packagePrice=nil } }
  let dateOf: (Date)->String = { value in var calendar=Calendar(identifier:.gregorian); calendar.timeZone=TimeZone(identifier:s.settings.timeZone)!; let c=calendar.dateComponents([.year,.month,.day],from:value); return String(format:"%04d-%02d-%02d",c.year!,c.month!,c.day!) }
  let consumptions=s.consumptions.filter { let date=dateOf($0.timestamp); return date >= from && date <= through && !$0.reversed }
  let measures=s.measurements.filter { $0.date >= from && $0.date <= through && (($0.kind.lowercased() == "weight" && privacy.includeWeight) || ($0.kind.lowercased() == "waist" && privacy.includeWaist)) }
  let activeOperations=Set(s.receipts.filter{$0.reversedBy == nil}.map(\.id))
  let waste=s.transactions.filter { let date=dateOf($0.timestamp); return activeOperations.contains($0.operationID) && date >= from && date <= through && [.waste,.spoilage].contains($0.kind) }.map { value in var v=value; if !privacy.includeNotes {v.reason=""}; return v }
  let purchases:[InventoryTransaction]=privacy.includeExpenses ? s.transactions.filter { let date=dateOf($0.timestamp); return activeOperations.contains($0.operationID) && $0.kind == .purchase && date >= from && date <= through }.map { value in var v=value; if !privacy.includeNotes {v.reason=""}; return v } : []
  var values=NutritionValues(); var warnings=[String]()
  if consumptions.isEmpty { warnings.append("No recorded consumption in range; nutrition is unknown") }
  for key in [\NutritionValues.calories,\.protein,\.carbohydrates,\.fat,\.fiber,\.sugar,\.sodium] { let ns=consumptions.map{$0.nutrition.values[keyPath:key]}; if !ns.isEmpty && ns.allSatisfy({$0 != nil}) {values[keyPath:key]=ns.compactMap{$0}.reduce(0,+)} }
  if !consumptions.isEmpty && !consumptions.allSatisfy({$0.nutrition.isComplete}) { warnings.append("Some consumption nutrition is incomplete") }
  let relevantPlans=s.plans.filter{$0.endDate >= from && $0.startDate <= through}
  let expenseLots=s.lots.filter{($0.purchaseDate ?? "") >= from && ($0.purchaseDate ?? "") <= through}
  let datedExpenses=expenseLots.map(\.price)
  // A context total is denominated in the exported profile currency. Travel
  // purchases remain individually visible, but no exchange rate is invented.
  let compatibleCurrency=expenseLots.allSatisfy{$0.currency == s.settings.currency}
  let spending:Decimal? = privacy.includeExpenses && compatibleCurrency && !datedExpenses.isEmpty && datedExpenses.allSatisfy({$0 != nil}) ? datedExpenses.compactMap{$0}.reduce(0,+) : nil
  // Export relevant preferences and targets, rather than private device/reminder/Health settings.
  var settings=ApplicationSettings(preferredFoods:s.settings.preferredFoods,dislikes:s.settings.dislikes,equipment:s.settings.equipment,timeZone:s.settings.timeZone,currency:s.settings.currency,targets:s.settings.targets)
  if privacy.includeProfile { settings.displayName=s.settings.displayName; settings.age=s.settings.age; settings.heightCM=s.settings.heightCM }
  let context=WeeklyContext(from:from,through:through,privacy:privacy,settings:settings,batches:s.batches.filter{$0.remainingPortions > 0},consumptions:consumptions,measurements:measures,waste:waste,purchases:purchases,plans:relevantPlans,nutritionSummary:.init(values:values,warnings:warnings),grocerySpending:spending)
  let events=s.events.filter{$0.date >= from && $0.date <= through && (privacy.includeActivity || !["gym","activity","workout"].contains($0.type.lowercased()))}
  let payload=DocumentPayload(ingredients:s.ingredients,lots:s.lots,recipes:s.recipes,meals:s.meals.filter{$0.date >= from && $0.date <= through},events:events,tasks:s.tasks.filter{$0.date >= from && $0.date <= through},shopping:s.shopping,context:context)
  return try CoreJSON.encoder().encode(DocumentEnvelope(documentType:.weeklyContext,documentID:UUID().uuidString,payload:payload))
 }
}
