import Foundation

/// Read-only stock calculations. Persisted status strings and accounting history
/// are retained; `active` is a compatibility alias for the canonical `available`.
public enum InventoryStock {
    public static func isAvailable(_ lot: InventoryLot) -> Bool {
        ["available", "active"].contains(lot.status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }
    public static func hasStock(_ lot: InventoryLot) -> Bool {
        isAvailable(lot) && (lot.confidence == .unknown || lot.remainingQuantity == nil || (lot.remainingQuantity ?? 0) > 0)
    }
    public static func isKnownUsable(_ lot: InventoryLot) -> Bool {
        isAvailable(lot) && lot.confidence != .unknown && (lot.remainingQuantity ?? 0) > 0
    }
    /// Conversion goes directly from a lot's unit to the requested unit, avoiding
    /// a lossy round trip through the ingredient's default unit during cooking.
    public static func knownQuantity(of lot: InventoryLot, ingredient: IngredientDefinition, unit: MeasureUnit) throws -> Decimal? {
        guard lot.ingredientID == ingredient.id, isKnownUsable(lot), let quantity = lot.remainingQuantity else { return nil }
        return try UnitConverter.convert(quantity, from: lot.unit, to: unit, ingredient: ingredient)
    }
    public static func summary(for ingredient: IngredientDefinition, lots: [InventoryLot], unit: MeasureUnit? = nil) -> InventoryStockSummary {
        let target = unit ?? ingredient.defaultUnit
        var groups: [MeasureUnit: InventoryStockGroup] = [:], unknownIDs: [String] = []
        for lot in lots where lot.ingredientID == ingredient.id && isAvailable(lot) {
            guard lot.confidence != .unknown, let remaining = lot.remainingQuantity else { unknownIDs.append(lot.id); continue }
            guard remaining > 0 else { continue }
            let converted = try? knownQuantity(of: lot, ingredient: ingredient, unit: target)
            // Keep quantities in their original units if no explicit conversion
            // exists. They remain visible but cannot offset demand in target units.
            let groupUnit = converted == nil ? lot.unit : target
            let quantity = converted ?? remaining
            var group = groups[groupUnit] ?? InventoryStockGroup(unit: groupUnit)
            let sourceIsMass = [MeasureUnit.g,.kg].contains(lot.unit), targetIsMass = [MeasureUnit.g,.kg].contains(groupUnit)
            let sourceIsVolume = [MeasureUnit.ml,.l,.tsp,.tbsp].contains(lot.unit), targetIsVolume = [MeasureUnit.ml,.l,.tsp,.tbsp].contains(groupUnit)
            let estimatedDensity = ingredient.densityConfidence == .estimated && ((sourceIsMass && targetIsVolume) || (sourceIsVolume && targetIsMass))
            let estimatedServing = ingredient.servingWeightConfidence == .estimated && lot.unit != groupUnit && (lot.unit == .count || groupUnit == .count)
            if lot.confidence == .estimated || estimatedDensity || estimatedServing { group.estimatedQuantity += quantity } else { group.exactQuantity += quantity }
            groups[groupUnit] = group
        }
        let ordered = groups.values.sorted { lhs, rhs in
            if lhs.unit == target { return rhs.unit != target }
            if rhs.unit == target { return false }
            return lhs.unit.rawValue < rhs.unit.rawValue
        }
        return InventoryStockSummary(unit: target, groups: ordered, unknownLotIDs: unknownIDs.sorted())
    }
}

public struct InventoryStockGroup: Equatable, Identifiable, Sendable {
    public var id: MeasureUnit { unit }
    public let unit: MeasureUnit
    public internal(set) var exactQuantity: Decimal = 0
    public internal(set) var estimatedQuantity: Decimal = 0
    public var quantity: Decimal { exactQuantity + estimatedQuantity }
}

public struct InventoryStockSummary: Equatable, Sendable {
    public let unit: MeasureUnit
    public let groups: [InventoryStockGroup]
    public let unknownLotIDs: [String]
    /// Only known, explicitly convertible stock can offset demand in this unit.
    public var knownQuantity: Decimal { groups.filter { $0.unit == unit }.reduce(0) { $0 + $1.quantity } }
    public var hasEstimatedQuantity: Bool { groups.contains { $0.unit == unit && $0.estimatedQuantity > 0 } }
    public var hasUnknownQuantity: Bool { !unknownLotIDs.isEmpty }
    public var hasStock: Bool { !groups.isEmpty || hasUnknownQuantity }
    public var unconvertedUnits: [MeasureUnit] { groups.filter { $0.unit != unit }.map(\.unit) }
}
