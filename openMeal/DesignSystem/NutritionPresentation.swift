import Foundation
import OpenMealCore

/// Presentation distinguishes a complete planning estimate from a partial known subtotal.
enum NutritionPresentation {
    static func status(_ estimate: NutritionEstimate) -> String {
        if estimate.hasCompleteMacros {
            if estimate.hasEstimates { return "Estimated complete total" }
            if estimate.referenceKinds == [.productLabel] { return "Product-label nutrition" }
            return "Calculated total"
        }
        return estimate.knownValues?.calories != nil || estimate.values.calories != nil ? "Known subtotal — nutrition incomplete" : "Nutrition incomplete"
    }
    static func nutrient(_ label: String, key: KeyPath<NutritionValues, Decimal?>, unit: String, estimate: NutritionEstimate) -> String {
        if let complete = estimate.values[keyPath: key] { return "\(label): \(estimate.hasEstimates ? "≈" : "")\(Format.number(complete)) \(unit)" }
        if let known = estimate.knownValues?[keyPath: key] { return "\(label): Known subtotal \(Format.number(known)) \(unit)" }
        return "\(label): Unknown"
    }
}
