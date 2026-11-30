import Foundation

public enum BatchStage: String, Codable, CaseIterable, Sendable { case rawMarinated, readyToEat }
public enum NutritionReferenceKind: String, Codable, Sendable { case genericEstimate, productLabel }
public struct NutritionReference: Codable, Equatable, Sendable {
    public var values: NutritionValues
    public var referenceQuantity: Decimal
    public var referenceUnit: MeasureUnit
    public var basis: NutritionBasis
    public var source: String
    public var kind: NutritionReferenceKind
    public init(values: NutritionValues, referenceQuantity: Decimal = 100, referenceUnit: MeasureUnit = .g, basis: NutritionBasis = .asSold, source: String, kind: NutritionReferenceKind = .genericEstimate) {
        self.values=values; self.referenceQuantity=referenceQuantity; self.referenceUnit=referenceUnit; self.basis=basis; self.source=source; self.kind=kind
    }
}
public struct RecipeBatchInput: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var recipeID: String
    public var portions: Decimal
    public var requirementID: String?
    public init(id: String = UUID().uuidString, recipeID: String, portions: Decimal, requirementID: String? = nil) { self.id=id; self.recipeID=recipeID; self.portions=portions; self.requirementID=requirementID }
}
public struct BatchInputUse: Codable, Equatable, Identifiable, Sendable {
    public var id: String { batchID }
    public var batchID: String
    public var portions: Decimal
    public init(batchID: String, portions: Decimal) { self.batchID=batchID; self.portions=portions }
}
public struct PlannedPortion: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var mealID: String?
    public var rawProteinGrams: Decimal?
    public var storage: String
    public init(id: String, mealID: String? = nil, rawProteinGrams: Decimal? = nil, storage: String = "Freezer") { self.id=id; self.mealID=mealID; self.rawProteinGrams=rawProteinGrams; self.storage=storage }
}
public struct BatchPortionRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var measuredWeightGrams: Decimal?
    public var storage: String
    public init(id: String, measuredWeightGrams: Decimal? = nil, storage: String) { self.id=id; self.measuredWeightGrams=measuredWeightGrams; self.storage=storage }
}
public extension PreparedBatch { var effectiveStage: BatchStage { stage ?? .readyToEat } }
