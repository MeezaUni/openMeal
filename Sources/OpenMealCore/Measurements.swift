import Foundation

/// Converts explicit quantities. Conversion keys use `from:to`, e.g. `pinch:g`.
public enum UnitConverter {
    public static func convert(_ amount: Decimal, from: MeasureUnit, to: MeasureUnit, ingredient: IngredientDefinition? = nil) throws -> Decimal {
        try DecimalRules.nonnegative(amount, "Quantity")
        if from == to { return amount }
        var edges: [MeasureUnit: [(unit: MeasureUnit, factor: Decimal, divide: Bool)]] = [:]
        func bridge(_ a: MeasureUnit, _ b: MeasureUnit, _ factor: Decimal) throws {
            try DecimalRules.positive(factor, "Conversion factor")
            // Divide the quantity on reverse edges: precomputing 1/factor can
            // turn an exact whole package (360g / 60g) into 5.999… pieces.
            edges[a, default: []].append((b, factor, false)); edges[b, default: []].append((a, factor, true))
        }
        try bridge(.kg, .g, 1000); try bridge(.l, .ml, 1000)
        try bridge(.tsp, .ml, 5); try bridge(.tbsp, .ml, 15)
        if let ingredient {
            if let density = ingredient.densityGramsPerML { try bridge(.ml, .g, density) }
            if let weight = ingredient.servingWeightGrams { try bridge(.count, .g, weight) }
            for key in ingredient.conversions.keys.sorted() {
                let parts = key.split(separator: ":").map(String.init)
                guard parts.count == 2, let a = MeasureUnit(rawValue: parts[0]), let b = MeasureUnit(rawValue: parts[1]) else { throw DomainError("Conversion keys must use from:to units") }
                try bridge(a, b, ingredient.conversions[key]!)
            }
        }
        // Retain a ratio through the path so a reverse bridge followed by a
        // forward bridge (1g / 3g-per-ml * 3 pieces-per-ml) stays exactly one.
        var queue: [(MeasureUnit, Decimal, Decimal)] = [(from, amount, 1)], visited: Set<MeasureUnit> = [from]
        while !queue.isEmpty {
            let (unit, numerator, denominator) = queue.removeFirst()
            for (next, factor, divide) in edges[unit, default: []] where !visited.contains(next) {
                let nextNumerator = divide ? numerator : numerator * factor
                let nextDenominator = divide ? denominator * factor : denominator
                try DecimalRules.nonnegative(nextNumerator, "Conversion numerator")
                try DecimalRules.positive(nextDenominator, "Conversion denominator")
                if next == to {
                    let converted = nextNumerator / nextDenominator
                    try DecimalRules.nonnegative(converted, "Converted quantity")
                    return converted
                }
                visited.insert(next); queue.append((next, nextNumerator, nextDenominator))
            }
        }
        throw DomainError("An ingredient-specific conversion is required for \(from.rawValue) to \(to.rawValue)")
    }
}

internal enum DecimalRules {
    static func nonnegative(_ value: Decimal, _ name: String) throws {
        guard !value.isNaN, value >= 0 else { throw DomainError("\(name) must be a finite nonnegative decimal") }
    }
    static func positive(_ value: Decimal, _ name: String) throws {
        try nonnegative(value, name)
        guard value > 0 else { throw DomainError("\(name) must be greater than zero") }
    }
    static func nutrition(_ values: NutritionValues) throws {
        for key in NutritionEngine.keys { if let value = values[keyPath: key] { try nonnegative(value, "Nutrient") } }
    }
}

public enum NutritionEngine {
    internal static var keys: [WritableKeyPath<NutritionValues, Decimal?>] { [\.calories, \.protein, \.carbohydrates, \.fat, \.fiber, \.sugar, \.sodium] }
    private static let labels = ["calories", "protein", "carbohydrates", "fat", "fiber", "sugar", "sodium"]
    public static func estimate(_ lines: [RecipeIngredient], ingredients: [IngredientDefinition]) throws -> NutritionEstimate {
        var estimates: [NutritionEstimate] = []
        for line in lines {
            try DecimalRules.nonnegative(line.quantity, "Ingredient quantity")
            if line.quantity == 0 { continue }
            guard let ingredient = ingredients.first(where: { $0.id == line.ingredientID }) else { throw DomainError("Missing ingredient \(line.ingredientID)") }
            try DecimalRules.positive(ingredient.referenceQuantity, "Nutrition reference quantity")
            try DecimalRules.nutrition(ingredient.nutrition)
            var contribution = NutritionEstimate()
            func converted(to unit: MeasureUnit, basis: NutritionBasis) -> Decimal? {
                guard line.basis == basis, basis != .unspecified else {
                    contribution.warnings.append("\(ingredient.name): nutrition basis \(basis.rawValue) cannot estimate \(line.basis.rawValue) quantity")
                    return nil
                }
                do { return try UnitConverter.convert(line.quantity, from: line.unit, to: unit, ingredient: ingredient) }
                catch { contribution.warnings.append("\(ingredient.name): \(error.localizedDescription)"); return nil }
            }
            let quantity = converted(to: ingredient.referenceUnit, basis: ingredient.basis)
            var referenceQuantity: Decimal?
            if let reference = line.nutritionReference, keys.contains(where: { ingredient.nutrition[keyPath: $0] == nil }) {
                try DecimalRules.positive(reference.referenceQuantity, "Nutrition reference quantity")
                try DecimalRules.nutrition(reference.values)
                guard !reference.source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DomainError("Nutrition reference requires an identifiable source") }
                referenceQuantity = converted(to: reference.referenceUnit, basis: reference.basis)
            }
            var usedReference = false
            for (index, key) in keys.enumerated() {
                if let value = ingredient.nutrition[keyPath: key], let quantity {
                    contribution.values[keyPath: key] = value * quantity / ingredient.referenceQuantity
                } else if ingredient.nutrition[keyPath: key] == nil, let reference = line.nutritionReference, let value = reference.values[keyPath: key], let referenceQuantity {
                    contribution.values[keyPath: key] = value * referenceQuantity / reference.referenceQuantity
                    usedReference = true
                }
                if let value = contribution.values[keyPath: key] { try DecimalRules.nonnegative(value, "Estimated nutrient") }
                else { contribution.warnings.append("\(ingredient.name): \(labels[index]) is unknown") }
            }
            if usedReference, let reference = line.nutritionReference {
                let kind = reference.kind == .genericEstimate ? "generic estimate" : "product label"
                contribution.warnings.append("\(ingredient.name): \(kind) from \(reference.source) (per \(reference.referenceQuantity) \(reference.referenceUnit.rawValue), \(reference.basis.rawValue))")
            }
            estimates.append(contribution)
        }
        guard !estimates.isEmpty else { return .init(warnings: ["No ingredient nutrition is available"]) }
        return combine(estimates)
    }

    /// Expands prepared components by their own recipe yield, never by guessed cooked weights.
    public static func estimate(recipe: Recipe, recipes: [Recipe], ingredients: [IngredientDefinition]) throws -> NutritionEstimate {
        func expand(_ recipe: Recipe, path: Set<String>) throws -> NutritionEstimate {
            guard !path.contains(recipe.id) else { throw DomainError("Recipe batch inputs contain a cycle at \(recipe.name)") }
            try DecimalRules.positive(recipe.servings, "Recipe servings")
            let nextPath = path.union([recipe.id])
            var estimates: [NutritionEstimate] = []
            if !recipe.ingredients.isEmpty { estimates.append(try estimate(recipe.ingredients, ingredients: ingredients)) }
            for input in recipe.batchInputs ?? [] {
                try DecimalRules.positive(input.portions, "Batch input portions")
                guard let source = recipes.first(where: { $0.id == input.recipeID }) else { throw DomainError("Missing batch input recipe \(input.recipeID)") }
                let sourceEstimate = try expand(source, path: nextPath)
                estimates.append(scale(sourceEstimate, numerator: input.portions, denominator: source.servings))
            }
            return estimates.isEmpty ? .init(warnings: ["No ingredient nutrition is available"]) : combine(estimates)
        }
        return try expand(recipe, path: [])
    }

    /// Sums saved estimates without replacing unavailable contributions with zero.
    public static func combine(_ estimates: [NutritionEstimate]) -> NutritionEstimate {
        guard !estimates.isEmpty else { return .init() }
        var result = NutritionEstimate(warnings: estimates.flatMap(\.warnings), knownValues: .init())
        for key in keys {
            var complete = true
            var subtotal: Decimal?
            for estimate in estimates {
                if estimate.values[keyPath: key] == nil { complete = false }
                if let known = estimate.values[keyPath: key] ?? estimate.knownValues?[keyPath: key] {
                    subtotal = (subtotal ?? 0) + known
                }
            }
            result.knownValues?[keyPath: key] = subtotal
            result.values[keyPath: key] = complete ? subtotal : nil
        }
        return result
    }
    /// Scales an existing snapshot. Callers supply nonnegative numerator and positive denominator.
    public static func scale(_ estimate: NutritionEstimate, numerator: Decimal, denominator: Decimal) -> NutritionEstimate {
        var result = estimate
        for key in keys {
            if let value = estimate.values[keyPath: key] { result.values[keyPath: key] = value * numerator / denominator }
            if let value = estimate.knownValues?[keyPath: key] { result.knownValues?[keyPath: key] = value * numerator / denominator }
        }
        return result
    }
}
