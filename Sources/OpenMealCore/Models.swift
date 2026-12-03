import Foundation

public enum MeasureUnit: String, Codable, CaseIterable, Sendable { case g, kg, ml, l, count, tsp, tbsp, pinch }
public enum NutritionBasis: String, Codable, CaseIterable, Sendable { case raw, cooked, asSold, unspecified }
public enum QuantityConfidence: String, Codable, CaseIterable, Sendable { case exact, estimated, unknown }
public enum MealState: String, Codable, CaseIterable, Sendable { case planned, preparing, prepared, consumed, partiallyConsumed, skipped, rescheduled }
public enum LedgerKind: String, Codable, Sendable { case purchase, preparation, consumption, adjustment, waste, spoilage, transfer, reversal }

public struct DomainError: Error, LocalizedError, Equatable, Sendable {
    public var message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}

public struct NutritionValues: Codable, Equatable, Sendable {
    public var calories: Decimal?
    public var protein: Decimal?
    public var carbohydrates: Decimal?
    public var fat: Decimal?
    public var fiber: Decimal?
    public var sugar: Decimal?
    public var sodium: Decimal?
    public init(calories: Decimal? = nil, protein: Decimal? = nil, carbohydrates: Decimal? = nil, fat: Decimal? = nil, fiber: Decimal? = nil, sugar: Decimal? = nil, sodium: Decimal? = nil) {
        self.calories=calories; self.protein=protein; self.carbohydrates=carbohydrates; self.fat=fat; self.fiber=fiber; self.sugar=sugar; self.sodium=sodium
    }
}

public struct NutritionEstimate: Codable, Equatable, Sendable {
    public var values: NutritionValues
    public var warnings: [String]
    public var knownValues: NutritionValues?
    /// Provenance of calculated contributions; absent in legacy snapshots.
    public var referenceKinds: [NutritionReferenceKind]?
    public init(values: NutritionValues = .init(), warnings: [String] = [], knownValues: NutritionValues? = nil, referenceKinds: [NutritionReferenceKind]? = nil) { self.values=values; self.warnings=warnings; self.knownValues=knownValues; self.referenceKinds=referenceKinds }
    public var hasCompleteMacros: Bool { values.calories != nil && values.protein != nil && values.carbohydrates != nil && values.fat != nil }
    public var hasEstimates: Bool { referenceKinds?.contains(.genericEstimate) == true }
    /// Completeness concerns calories and major macros; missing trace nutrients and source notes remain visible separately.
    public var isComplete: Bool { hasCompleteMacros }
}

public struct ShoppingPreference: Codable, Equatable, Sendable {
    /// Minimum reserve and package size both use this explicit unit.
    public var unit: MeasureUnit
    public var minimumQuantity: Decimal?
    public var packageQuantity: Decimal?
    public var preferredStore: String?
    public var packagePrice: Decimal?
    public var currency: String
    public init(unit: MeasureUnit, minimumQuantity: Decimal? = nil, packageQuantity: Decimal? = nil, preferredStore: String? = nil, packagePrice: Decimal? = nil, currency: String = "INR") {
        self.unit=unit; self.minimumQuantity=minimumQuantity; self.packageQuantity=packageQuantity; self.preferredStore=preferredStore; self.packagePrice=packagePrice; self.currency=currency
    }
}

public struct IngredientDefinition: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var aliases: [String]
    public var category: String
    public var defaultUnit: MeasureUnit
    public var brand: String?
    public var barcode: String?
    public var imageID: String?
    public var nutrition: NutritionValues
    public var referenceQuantity: Decimal
    public var referenceUnit: MeasureUnit
    public var basis: NutritionBasis
    public var servingWeightGrams: Decimal?
    public var densityGramsPerML: Decimal?
    public var conversions: [String: Decimal]
    public var source: String?
    public var notes: String?
    public var archived: Bool
    public var shoppingPreference: ShoppingPreference?
    public var nutritionKind: NutritionReferenceKind?
    public var servingWeightConfidence: QuantityConfidence?
    public var servingWeightSource: String?
    public var densityConfidence: QuantityConfidence?
    public var densitySource: String?
    public init(id: String = UUID().uuidString, name: String, aliases: [String] = [], category: String = "Other", defaultUnit: MeasureUnit = .g, brand: String? = nil, barcode: String? = nil, imageID: String? = nil, nutrition: NutritionValues = .init(), referenceQuantity: Decimal = 100, referenceUnit: MeasureUnit = .g, basis: NutritionBasis = .raw, servingWeightGrams: Decimal? = nil, densityGramsPerML: Decimal? = nil, conversions: [String:Decimal] = [:], source: String? = nil, notes: String? = nil, archived: Bool = false, shoppingPreference: ShoppingPreference? = nil, nutritionKind: NutritionReferenceKind? = nil, servingWeightConfidence: QuantityConfidence? = nil, servingWeightSource: String? = nil, densityConfidence: QuantityConfidence? = nil, densitySource: String? = nil) {
        self.id=id; self.name=name; self.aliases=aliases; self.category=category; self.defaultUnit=defaultUnit; self.brand=brand; self.barcode=barcode; self.imageID=imageID; self.nutrition=nutrition; self.referenceQuantity=referenceQuantity; self.referenceUnit=referenceUnit; self.basis=basis; self.servingWeightGrams=servingWeightGrams; self.densityGramsPerML=densityGramsPerML; self.conversions=conversions; self.source=source; self.notes=notes; self.archived=archived
        self.shoppingPreference=shoppingPreference
        self.nutritionKind=nutritionKind; self.servingWeightConfidence=servingWeightConfidence; self.servingWeightSource=servingWeightSource; self.densityConfidence=densityConfidence; self.densitySource=densitySource
    }
}

public struct InventoryLot: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var ingredientID: String
    public var originalQuantity: Decimal?
    public var remainingQuantity: Decimal?
    public var unit: MeasureUnit
    public var confidence: QuantityConfidence
    public var purchaseDate: String?
    public var price: Decimal?
    public var currency: String
    public var storage: String
    public var expiryDate: String?
    public var openedDate: String?
    public var frozenDate: String?
    public var isOpened: Bool
    public var status: String
    public var notes: String?
    public init(id: String = UUID().uuidString, ingredientID: String, originalQuantity: Decimal? = nil, remainingQuantity: Decimal? = nil, unit: MeasureUnit = .g, confidence: QuantityConfidence = .unknown, purchaseDate: String? = nil, price: Decimal? = nil, currency: String = "INR", storage: String = "Pantry", expiryDate: String? = nil, openedDate: String? = nil, frozenDate: String? = nil, isOpened: Bool = false, status: String = "available", notes: String? = nil) {
        self.id=id; self.ingredientID=ingredientID; self.originalQuantity=originalQuantity; self.remainingQuantity=remainingQuantity; self.unit=unit; self.confidence=confidence; self.purchaseDate=purchaseDate; self.price=price; self.currency=currency; self.storage=storage; self.expiryDate=expiryDate; self.openedDate=openedDate; self.frozenDate=frozenDate; self.isOpened=isOpened; self.status=status; self.notes=notes
    }
}

public struct InventoryTransaction: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var operationID: String
    public var timestamp: Date
    public var kind: LedgerKind
    public var ingredientID: String?
    public var lotID: String?
    public var batchID: String?
    public var quantity: Decimal
    public var unit: MeasureUnit
    public var reason: String
    public var mealID: String?
    public var reversesOperationID: String?
    public init(id: String = UUID().uuidString, operationID: String, timestamp: Date = .now, kind: LedgerKind, ingredientID: String? = nil, lotID: String? = nil, batchID: String? = nil, quantity: Decimal, unit: MeasureUnit, reason: String = "", mealID: String? = nil, reversesOperationID: String? = nil) {
        self.id=id; self.operationID=operationID; self.timestamp=timestamp; self.kind=kind; self.ingredientID=ingredientID; self.lotID=lotID; self.batchID=batchID; self.quantity=quantity; self.unit=unit; self.reason=reason; self.mealID=mealID; self.reversesOperationID=reversesOperationID
    }
}

public struct RecipeIngredient: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var ingredientID: String
    public var quantity: Decimal
    public var unit: MeasureUnit
    public var basis: NutritionBasis
    public var optional: Bool
    public var preparation: String?
    public var lotID: String?
    public var nutritionReference: NutritionReference?
    public var requiresStockMeasurement: Bool?
    public var stockQuantity: Decimal?
    public var stockDeductionPending: Bool?
    public var stockDeductionReason: String?
    public var quantityConfidence: QuantityConfidence?
    public init(id: String = UUID().uuidString, ingredientID: String, quantity: Decimal, unit: MeasureUnit = .g, basis: NutritionBasis = .raw, optional: Bool = false, preparation: String? = nil, lotID: String? = nil, nutritionReference: NutritionReference? = nil, requiresStockMeasurement: Bool? = nil, stockQuantity: Decimal? = nil, stockDeductionPending: Bool? = nil, stockDeductionReason: String? = nil, quantityConfidence: QuantityConfidence? = nil) {
        self.id=id; self.ingredientID=ingredientID; self.quantity=quantity; self.unit=unit; self.basis=basis; self.optional=optional; self.preparation=preparation; self.lotID=lotID; self.nutritionReference=nutritionReference; self.requiresStockMeasurement=requiresStockMeasurement; self.stockQuantity=stockQuantity; self.stockDeductionPending=stockDeductionPending; self.stockDeductionReason=stockDeductionReason; self.quantityConfidence=quantityConfidence
    }
}

public struct RecipeStep: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var text: String
    public var timerSeconds: Int?
    public var temperatureC: Decimal?
    public init(id: String = UUID().uuidString, text: String, timerSeconds: Int? = nil, temperatureC: Decimal? = nil) { self.id=id; self.text=text; self.timerSeconds=timerSeconds; self.temperatureC=temperatureC }
}

public struct Recipe: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var revision: Int
    public var name: String
    public var description: String
    public var imageID: String?
    public var category: String
    public var cuisine: String
    public var prepMinutes: Int
    public var cookMinutes: Int
    public var marinateMinutes: Int
    public var servings: Decimal
    public var yieldQuantity: Decimal?
    public var yieldUnit: MeasureUnit?
    public var equipment: [String]
    public var ingredients: [RecipeIngredient]
    public var steps: [RecipeStep]
    public var storageGuidance: String?
    public var safety: String?
    public var substitutions: [String]
    public var tags: [String]
    public var source: String?
    public var notes: String?
    public var archived: Bool
    public var favorite: Bool
    public var stage: BatchStage?
    public var rawProteinIngredientID: String?
    public var batchInputs: [RecipeBatchInput]?
    public init(id: String = UUID().uuidString, revision: Int = 1, name: String, description: String = "", imageID: String? = nil, category: String = "Meal", cuisine: String = "", prepMinutes: Int = 0, cookMinutes: Int = 0, marinateMinutes: Int = 0, servings: Decimal = 1, yieldQuantity: Decimal? = nil, yieldUnit: MeasureUnit? = nil, equipment: [String] = [], ingredients: [RecipeIngredient] = [], steps: [RecipeStep] = [], storageGuidance: String? = nil, safety: String? = nil, substitutions: [String] = [], tags: [String] = [], source: String? = nil, notes: String? = nil, archived: Bool = false, favorite: Bool = false, stage: BatchStage? = nil, batchInputs: [RecipeBatchInput]? = nil, rawProteinIngredientID: String? = nil) {
        self.id=id; self.revision=revision; self.name=name; self.description=description; self.imageID=imageID; self.category=category; self.cuisine=cuisine; self.prepMinutes=prepMinutes; self.cookMinutes=cookMinutes; self.marinateMinutes=marinateMinutes; self.servings=servings; self.yieldQuantity=yieldQuantity; self.yieldUnit=yieldUnit; self.equipment=equipment; self.ingredients=ingredients; self.steps=steps; self.storageGuidance=storageGuidance; self.safety=safety; self.substitutions=substitutions; self.tags=tags; self.source=source; self.notes=notes; self.archived=archived; self.favorite=favorite; self.stage=stage; self.batchInputs=batchInputs; self.rawProteinIngredientID=rawProteinIngredientID
    }
}

public struct NutritionTarget: Codable, Equatable, Sendable {
    public var date: String?
    public var values: NutritionValues
    public var waterML: Decimal?
    public init(date: String? = nil, values: NutritionValues = .init(), waterML: Decimal? = nil) { self.date=date; self.values=values; self.waterML=waterML }
}

public struct MealPlan: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var revision: Int
    public var name: String
    public var startDate: String
    public var endDate: String
    public var timeZone: String
    public var targets: [NutritionTarget]
    public var archived: Bool
    public var notes: String?
    public init(id: String = UUID().uuidString, revision: Int = 1, name: String, startDate: String, endDate: String, timeZone: String = "Asia/Kolkata", targets: [NutritionTarget] = [], archived: Bool = false, notes: String? = nil) { self.id=id; self.revision=revision; self.name=name; self.startDate=startDate; self.endDate=endDate; self.timeZone=timeZone; self.targets=targets; self.archived=archived; self.notes=notes }
}

public struct ScheduledMeal: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var planID: String
    public var recipeID: String
    public var name: String
    public var date: String
    public var time: String
    public var timeZone: String
    public var type: String
    public var servings: Decimal
    public var status: MealState
    public var batchID: String?
    public var portionIDs: [String]?
    public var notes: String?
    public init(id: String = UUID().uuidString, planID: String, recipeID: String, name: String, date: String, time: String, timeZone: String = "Asia/Kolkata", type: String = "Meal", servings: Decimal = 1, status: MealState = .planned, batchID: String? = nil, notes: String? = nil, portionIDs: [String]? = nil) { self.portionIDs=portionIDs; self.id=id; self.planID=planID; self.recipeID=recipeID; self.name=name; self.date=date; self.time=time; self.timeZone=timeZone; self.type=type; self.servings=servings; self.status=status; self.batchID=batchID; self.notes=notes }
}

public struct ScheduleEvent: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var type: String
    public var date: String
    public var startTime: String
    public var endTime: String
    public var timeZone: String
    public var reminderMinutes: Int?
    public var notes: String?
    public init(id: String = UUID().uuidString, title: String, type: String = "Custom", date: String, startTime: String, endTime: String, timeZone: String = "Asia/Kolkata", reminderMinutes: Int? = nil, notes: String? = nil) { self.id=id; self.title=title; self.type=type; self.date=date; self.startTime=startTime; self.endTime=endTime; self.timeZone=timeZone; self.reminderMinutes=reminderMinutes; self.notes=notes }
}

public struct PreparationTask: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var planID: String?
    public var mealID: String?
    public var batchID: String?
    public var title: String
    public var kind: String
    public var date: String
    public var time: String
    public var timeZone: String
    public var completed: Bool
    public var recipeID: String?
    public var batchRequirementID: String?
    public var portionID: String?
    public var quantity: Decimal?
    public var unit: MeasureUnit?
    public var fromStorage: String?
    public var toStorage: String?
    public var completionOperationID: String?
    public var notes: String?
    public init(id: String = UUID().uuidString, planID: String? = nil, mealID: String? = nil, batchID: String? = nil, title: String, kind: String = "prepare", date: String, time: String, timeZone: String = "Asia/Kolkata", completed: Bool = false, notes: String? = nil, recipeID: String? = nil, batchRequirementID: String? = nil, portionID: String? = nil, quantity: Decimal? = nil, unit: MeasureUnit? = nil, fromStorage: String? = nil, toStorage: String? = nil, completionOperationID: String? = nil) { self.recipeID=recipeID; self.batchRequirementID=batchRequirementID; self.portionID=portionID; self.quantity=quantity; self.unit=unit; self.fromStorage=fromStorage; self.toStorage=toStorage; self.completionOperationID=completionOperationID; self.id=id; self.planID=planID; self.mealID=mealID; self.batchID=batchID; self.title=title; self.kind=kind; self.date=date; self.time=time; self.timeZone=timeZone; self.completed=completed; self.notes=notes }
}

public struct PreparedBatch: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var recipeSnapshot: Recipe?
    public var actualIngredients: [RecipeIngredient]
    public var preparedAt: Date
    public var originalPortions: Decimal
    public var remainingPortions: Decimal
    public var preparedQuantity: Decimal?
    public var remainingQuantity: Decimal?
    public var unit: MeasureUnit
    public var nutrition: NutritionEstimate
    public var storage: String
    public var useByDate: String?
    public var frozenDate: String?
    public var defrostedDate: String?
    public var imageID: String?
    public var notes: String?
    public var status: String
    public var mealID: String?
    public var requirementID: String?
    public var stage: BatchStage?
    public var batchInputs: [BatchInputUse]?
    public var portionRecords: [BatchPortionRecord]?
    public var portionID: String?
    public var parentBatchID: String?
    public var assignedMealID: String?
    public var rawProteinGrams: Decimal?
    public var preparationTaskID: String?
    public init(id: String = UUID().uuidString, name: String, recipeSnapshot: Recipe? = nil, actualIngredients: [RecipeIngredient], preparedAt: Date = .now, originalPortions: Decimal = 1, remainingPortions: Decimal = 1, preparedQuantity: Decimal? = nil, remainingQuantity: Decimal? = nil, unit: MeasureUnit = .g, nutrition: NutritionEstimate = .init(), storage: String = "Refrigerator", useByDate: String? = nil, frozenDate: String? = nil, defrostedDate: String? = nil, imageID: String? = nil, notes: String? = nil, status: String = "available", mealID: String? = nil, requirementID: String? = nil, stage: BatchStage? = nil, batchInputs: [BatchInputUse]? = nil, portionRecords: [BatchPortionRecord]? = nil, portionID: String? = nil, parentBatchID: String? = nil, assignedMealID: String? = nil, rawProteinGrams: Decimal? = nil, preparationTaskID: String? = nil) { self.stage=stage; self.batchInputs=batchInputs; self.portionRecords=portionRecords; self.portionID=portionID; self.parentBatchID=parentBatchID; self.assignedMealID=assignedMealID; self.rawProteinGrams=rawProteinGrams; self.preparationTaskID=preparationTaskID; self.id=id; self.name=name; self.recipeSnapshot=recipeSnapshot; self.actualIngredients=actualIngredients; self.preparedAt=preparedAt; self.originalPortions=originalPortions; self.remainingPortions=remainingPortions; self.preparedQuantity=preparedQuantity; self.remainingQuantity=remainingQuantity; self.unit=unit; self.nutrition=nutrition; self.storage=storage; self.useByDate=useByDate; self.frozenDate=frozenDate; self.defrostedDate=defrostedDate; self.imageID=imageID; self.notes=notes; self.status=status; self.mealID=mealID; self.requirementID=requirementID }
}

public struct ConsumptionLog: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var operationID: String
    public var timestamp: Date
    /// Date eaten, independently of when this record was entered. Both fields are set together.
    public var consumedDate: String?
    public var consumedTimeZone: String?
    public var name: String
    public var mealID: String?
    public var batchID: String?
    public var portions: Decimal
    public var quantity: Decimal?
    public var unit: MeasureUnit?
    public var nutrition: NutritionEstimate
    public var ingredientsSnapshot: [RecipeIngredient]
    public var external: Bool
    public var reversed: Bool
    public init(id: String = UUID().uuidString, operationID: String, timestamp: Date = .now, name: String, mealID: String? = nil, batchID: String? = nil, portions: Decimal = 1, quantity: Decimal? = nil, unit: MeasureUnit? = nil, nutrition: NutritionEstimate, ingredientsSnapshot: [RecipeIngredient] = [], external: Bool = false, reversed: Bool = false, consumedDate: String? = nil, consumedTimeZone: String? = nil) { self.consumedDate=consumedDate; self.consumedTimeZone=consumedTimeZone; self.id=id; self.operationID=operationID; self.timestamp=timestamp; self.name=name; self.mealID=mealID; self.batchID=batchID; self.portions=portions; self.quantity=quantity; self.unit=unit; self.nutrition=nutrition; self.ingredientsSnapshot=ingredientsSnapshot; self.external=external; self.reversed=reversed }
    /// Explicit calendar days retain their identity during travel. Legacy logs use the requested zone.
    public func effectiveDate(timeZone: String) -> String {
        consumedDate ?? DateRules.dateString(timestamp, timeZone: timeZone)
    }
    internal func validateConsumedDate() throws {
        try Self.validateConsumedDate(consumedDate, timeZone: consumedTimeZone)
    }
    internal static func validateConsumedDate(_ date: String?, timeZone: String?) throws {
        guard (date == nil) == (timeZone == nil) else { throw DomainError("Date eaten and its time zone must be supplied together") }
        if let date, let timeZone {
            try DateRules.validateDate(date)
            guard TimeZone(identifier: timeZone) != nil,
                  timeZone.contains("/") || TimeZone.knownTimeZoneIdentifiers.contains(timeZone) || ["UTC", "GMT"].contains(timeZone) else { throw DomainError("Date eaten requires a valid IANA time zone") }
        }
    }
}

public struct BodyMeasurement: Codable, Equatable, Identifiable, Sendable {
    public var id: String; public var date: String; public var kind: String; public var value: Decimal; public var unit: String
    public init(id: String = UUID().uuidString, date: String, kind: String, value: Decimal, unit: String) { self.id=id; self.date=date; self.kind=kind; self.value=value; self.unit=unit }
}
public struct WaterLog: Codable, Equatable, Identifiable, Sendable {
    public var id: String; public var timestamp: Date; public var milliliters: Decimal
    public init(id: String = UUID().uuidString, timestamp: Date = .now, milliliters: Decimal) { self.id=id; self.timestamp=timestamp; self.milliliters=milliliters }
}
public struct ShoppingListItem: Codable, Equatable, Identifiable, Sendable {
    public var id: String; public var ingredientID: String?; public var name: String; public var quantity: Decimal; public var unit: MeasureUnit; public var store: String?; public var category: String; public var purchased: Bool; public var notes: String?
    public init(id: String = UUID().uuidString, ingredientID: String? = nil, name: String, quantity: Decimal, unit: MeasureUnit = .g, store: String? = nil, category: String = "Other", purchased: Bool = false, notes: String? = nil) { self.id=id; self.ingredientID=ingredientID; self.name=name; self.quantity=quantity; self.unit=unit; self.store=store; self.category=category; self.purchased=purchased; self.notes=notes }
}
public struct ImageAsset: Codable, Equatable, Identifiable, Sendable {
    public var id: String; public var fileName: String; public var byteCount: Int
    public init(id: String = UUID().uuidString, fileName: String, byteCount: Int) { self.id=id; self.fileName=fileName; self.byteCount=byteCount }
}
public struct ImportRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: String; public var revision: Int; public var fingerprint: String; public var documentType: String; public var importedAt: Date
    public init(id: String, revision: Int, fingerprint: String, documentType: String, importedAt: Date = .now) { self.id=id; self.revision=revision; self.fingerprint=fingerprint; self.documentType=documentType; self.importedAt=importedAt }
}
public struct OperationReceipt: Codable, Equatable, Identifiable, Sendable {
    public var id: String; public var fingerprint: String; public var reversedBy: String?; public var undo: OperationUndo?
    public init(id: String, fingerprint: String, reversedBy: String? = nil, undo: OperationUndo? = nil) { self.id=id; self.fingerprint=fingerprint; self.reversedBy=reversedBy; self.undo=undo }
}
public struct OperationUndo: Codable, Equatable, Sendable {
    public var lotsBefore: [InventoryLot]; public var lotsAfter: [InventoryLot]
    public var batchesBefore: [PreparedBatch]; public var batchesAfter: [PreparedBatch]
    public var mealsBefore: [ScheduledMeal]; public var mealsAfter: [ScheduledMeal]
    public var consumptionIDs: [String]
    public var tasksBefore: [PreparationTask]?
    public var tasksAfter: [PreparationTask]?
    public init(lotsBefore: [InventoryLot] = [], lotsAfter: [InventoryLot] = [], batchesBefore: [PreparedBatch] = [], batchesAfter: [PreparedBatch] = [], mealsBefore: [ScheduledMeal] = [], mealsAfter: [ScheduledMeal] = [], consumptionIDs: [String] = [], tasksBefore: [PreparationTask]? = nil, tasksAfter: [PreparationTask]? = nil) { self.tasksBefore=tasksBefore; self.tasksAfter=tasksAfter; self.lotsBefore=lotsBefore; self.lotsAfter=lotsAfter; self.batchesBefore=batchesBefore; self.batchesAfter=batchesAfter; self.mealsBefore=mealsBefore; self.mealsAfter=mealsAfter; self.consumptionIDs=consumptionIDs }
}
public struct HealthSyncRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: String; public var revision: Int; public var sampleIDs: [String]
    public init(id: String, revision: Int = 1, sampleIDs: [String] = []) { self.id=id; self.revision=revision; self.sampleIDs=sampleIDs }
}
public struct ApplicationSettings: Codable, Equatable, Sendable {
    public var displayName: String; public var age: Int?; public var heightCM: Decimal?; public var preferredFoods: [String]; public var dislikes: [String]; public var equipment: [String]; public var timeZone: String; public var currency: String; public var appearance: String; public var targets: NutritionTarget; public var activePlanID: String?; public var reminderCategories: [String]; public var reminderLeadMinutes: Int; public var quietStartHour: Int; public var quietEndHour: Int; public var keepScreenAwake: Bool; public var healthEnabled: Bool
    public init(displayName: String = "", age: Int? = nil, heightCM: Decimal? = nil, preferredFoods: [String] = [], dislikes: [String] = [], equipment: [String] = [], timeZone: String = "Asia/Kolkata", currency: String = "INR", appearance: String = "system", targets: NutritionTarget = .init(), activePlanID: String? = nil, reminderCategories: [String] = [], reminderLeadMinutes: Int = 10, quietStartHour: Int = 22, quietEndHour: Int = 7, keepScreenAwake: Bool = false, healthEnabled: Bool = false) { self.displayName=displayName; self.age=age; self.heightCM=heightCM; self.preferredFoods=preferredFoods; self.dislikes=dislikes; self.equipment=equipment; self.timeZone=timeZone; self.currency=currency; self.appearance=appearance; self.targets=targets; self.activePlanID=activePlanID; self.reminderCategories=reminderCategories; self.reminderLeadMinutes=reminderLeadMinutes; self.quietStartHour=quietStartHour; self.quietEndHour=quietEndHour; self.keepScreenAwake=keepScreenAwake; self.healthEnabled=healthEnabled }
}

public struct StoreState: Codable, Equatable, Sendable {
    public var schemaVersion: Int = 1
    public var ingredients: [IngredientDefinition] = []
    public var lots: [InventoryLot] = []
    public var transactions: [InventoryTransaction] = []
    public var recipes: [Recipe] = []
    public var plans: [MealPlan] = []
    public var meals: [ScheduledMeal] = []
    public var events: [ScheduleEvent] = []
    public var tasks: [PreparationTask] = []
    public var batches: [PreparedBatch] = []
    public var batchRequirements: [BatchRequirement] = []
    public var consumptions: [ConsumptionLog] = []
    public var measurements: [BodyMeasurement] = []
    public var water: [WaterLog] = []
    public var shopping: [ShoppingListItem] = []
    public var images: [ImageAsset] = []
    public var imports: [ImportRecord] = []
    public var receipts: [OperationReceipt] = []
    public var healthSync: [HealthSyncRecord] = []
    public var timers: [CookingTimer] = []
    public var settings: ApplicationSettings = .init()
    public init() {}
}

public enum CoreJSON {
    // Foundation's .iso8601 strategy omits fractions. Preserve the Date's reference-epoch
    // fraction explicitly so backup/restore does not change ledger timestamp values.
    public static func encoder() -> JSONEncoder {
        let encoder=JSONEncoder(); encoder.outputFormatting=[.sortedKeys,.prettyPrinted]
        encoder.dateEncodingStrategy = .custom { date, writer in
            let interval=date.timeIntervalSinceReferenceDate
            guard interval.isFinite else { throw DomainError("Timestamp must be finite.") }
            let whole=floor(interval),fraction=interval-whole
            let formatter=ISO8601DateFormatter(); formatter.formatOptions=[.withInternetDateTime]
            let base=formatter.string(from:Date(timeIntervalSinceReferenceDate:whole))
            var text=base
            if fraction>0 {
                var tail=String(format:"%.17f",locale:Locale(identifier:"en_US_POSIX"),fraction)
                while tail.last=="0" {tail.removeLast()}
                text=String(base.dropLast())+String(tail.dropFirst())+"Z"
            }
            var container=writer.singleValueContainer(); try container.encode(text)
        }
        return encoder
    }
    public static func decoder() -> JSONDecoder {
        let decoder=JSONDecoder()
        decoder.dateDecodingStrategy = .custom { reader in
            let container=try reader.singleValueContainer()
            let text=try container.decode(String.self)
            let formatter=ISO8601DateFormatter(); formatter.formatOptions=[.withInternetDateTime]
            if text.hasSuffix("Z"),let dot=text.firstIndex(of:".") {
                let tail=String(text[text.index(after:dot)..<text.index(before:text.endIndex)])
                if !tail.isEmpty,tail.allSatisfy(\.isNumber),let fraction=Double("0."+tail),let base=formatter.date(from:String(text[..<dot])+"Z") {
                    return Date(timeIntervalSinceReferenceDate:base.timeIntervalSinceReferenceDate+fraction)
                }
            }
            if let date=formatter.date(from:text) {return date}
            formatter.formatOptions.insert(.withFractionalSeconds)
            if let date=formatter.date(from:text) {return date}
            throw DecodingError.dataCorruptedError(in:container,debugDescription:"Expected an RFC3339 timestamp.")
        }
        return decoder
    }
}
