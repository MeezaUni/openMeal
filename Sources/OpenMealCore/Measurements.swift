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
        var result = NutritionEstimate()
        guard !lines.isEmpty else { result.warnings = ["No ingredient nutrition is available"]; return result }
        var totals = Array<Decimal?>(repeating: 0, count: keys.count)
        for line in lines {
            try DecimalRules.nonnegative(line.quantity, "Ingredient quantity")
            if line.quantity == 0 { continue }
            guard let ingredient = ingredients.first(where: { $0.id == line.ingredientID }) else { throw DomainError("Missing ingredient \(line.ingredientID)") }
            try DecimalRules.positive(ingredient.referenceQuantity, "Nutrition reference quantity")
            try DecimalRules.nutrition(ingredient.nutrition)
            let basisMatches = line.basis == ingredient.basis && line.basis != .unspecified
            guard basisMatches else {
                totals = Array(repeating: nil, count: keys.count)
                result.warnings.append("\(ingredient.name): nutrition basis \(ingredient.basis.rawValue) cannot estimate \(line.basis.rawValue) quantity")
                continue
            }
            let converted: Decimal
            do { converted = try UnitConverter.convert(line.quantity, from: line.unit, to: ingredient.referenceUnit, ingredient: ingredient) }
            catch {
                totals = Array(repeating: nil, count: keys.count)
                result.warnings.append("\(ingredient.name): \(error.localizedDescription)")
                continue
            }
            for (index, key) in keys.enumerated() {
                if let value = ingredient.nutrition[keyPath: key], let total = totals[index] {
                    let next = total + value * converted / ingredient.referenceQuantity
                    try DecimalRules.nonnegative(next, "Estimated nutrient"); totals[index] = next
                } else {
                    totals[index] = nil
                    if ingredient.nutrition[keyPath: key] == nil { result.warnings.append("\(ingredient.name): \(labels[index]) is unknown") }
                }
            }
        }
        for (index, key) in keys.enumerated() { result.values[keyPath: key] = totals[index] }
        return result
    }
    internal static func scale(_ estimate: NutritionEstimate, numerator: Decimal, denominator: Decimal) -> NutritionEstimate {
        var result = estimate
        for key in keys { if let value = estimate.values[keyPath: key] { result.values[keyPath: key] = value * numerator / denominator } }
        return result
    }
}
