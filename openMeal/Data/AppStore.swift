import Foundation
import SwiftData
import Observation
import OpenMealCore

@Model final class Snapshot {
    @Attribute(.unique) var key: String
    var payload: Data
    var generation: Int
    init(payload: Data) { key = "main"; self.payload = payload; generation = 1 }
}

@MainActor @Observable final class AppStore {
    private(set) var state: StoreState
    var error: String?
    private let context: ModelContext
    private let saveContext: (ModelContext) throws -> Void
    private var snapshot: Snapshot?
    static func container(inMemory: Bool = false) throws -> ModelContainer {
        try ModelContainer(for: Snapshot.self, configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none))
    }
    init(container: ModelContainer, saveContext: @escaping (ModelContext) throws -> Void = { try $0.save() }) throws {
        let loadedContext = ModelContext(container)
        loadedContext.autosaveEnabled = false
        let records = try loadedContext.fetch(FetchDescriptor<Snapshot>())
        guard records.count <= 1 else { throw DomainError("Multiple databases found. Restore a validated backup before continuing.") }
        let loadedSnapshot = records.first
        let loadedState: StoreState
        if let loadedSnapshot {
            loadedState = try CoreJSON.decoder().decode(StoreState.self, from: loadedSnapshot.payload)
            try PlanImporter.validateState(loadedState)
        } else { loadedState = StoreState() }
        context = loadedContext
        self.saveContext = saveContext
        snapshot = loadedSnapshot
        state = loadedState
    }
    @discardableResult func commit(_ operation: (inout StoreState) throws -> Void) -> Bool {
        do { try transaction(operation); return true }
        catch { self.error = error.localizedDescription; return false }
    }
    func transaction(_ operation: (inout StoreState) throws -> Void) throws {
        var staged = state
        try operation(&staged)
        staged.schemaVersion = max(staged.schemaVersion, PlanImporter.minimumReaderVersion(for: staged))
        try PlanImporter.validateState(staged)
        let payload = try CoreJSON.encoder().encode(staged)
        do {
            if let snapshot { snapshot.payload = payload; snapshot.generation += 1 }
            else { let record = Snapshot(payload: payload); context.insert(record); snapshot = record }
            try saveContext(context)
        } catch {
            context.rollback()
            snapshot = try? context.fetch(FetchDescriptor<Snapshot>()).first
            throw error
        }
        state = staged
        error = nil
    }
    func restore(_ replacement: StoreState) throws { try transaction { $0 = replacement } }
    func ingredient(_ id: String) -> IngredientDefinition? { state.ingredients.first { $0.id == id } }
    func recipe(_ id: String) -> Recipe? { state.recipes.first { $0.id == id } }
    func meal(_ id: String) -> ScheduledMeal? { state.meals.first { $0.id == id } }
    func batch(_ id: String) -> PreparedBatch? { state.batches.first { $0.id == id } }
    func updateMeal(_ meal: ScheduledMeal) {
        commit { state in
            guard let index = state.meals.firstIndex(where: { $0.id == meal.id }) else { throw DomainError("Meal no longer exists.") }
            guard state.meals[index].batchID == nil, !state.consumptions.contains(where: { $0.mealID == meal.id && !$0.reversed }) else { throw DomainError("Prepared and consumed meals preserve their history. Create a new meal instead.") }
            state.meals[index] = meal
        }
    }
}

enum Format {
    static func duration(_ seconds: Int) -> String {
        let value = max(0, seconds)
        let minutes = value / 60, remainder = value % 60
        if minutes == 0 { return "\(remainder) sec" }
        return "\(minutes) min" + (remainder == 0 ? "" : " \(remainder) sec")
    }
    static func stockSummary(_ stock: InventoryStockSummary, locale: Locale = .current) -> String {
        var parts = stock.groups.map { group in
            let quantity = group.quantity < Decimal(string: "0.0005")! ? input(group.quantity) : number(group.quantity, locale: locale)
            return (group.estimatedQuantity > 0 ? "≈" : "") + quantity + " " + group.unit.rawValue + " in stock"
        }
        if stock.hasUnknownQuantity { parts.append("Quantity unknown") }
        return parts.isEmpty ? "No stock" : parts.joined(separator: " · ")
    }
    static func lotQuantity(_ lot: InventoryLot) -> String {
        guard lot.confidence != .unknown, let quantity = lot.remainingQuantity else { return "Quantity unknown" }
        let amount = quantity > 0 && quantity < Decimal(string: "0.0005")! ? input(quantity) : number(quantity)
        return (lot.confidence == .estimated ? "≈" : "") + amount + " " + lot.unit.rawValue
    }
    static func number(_ value: Decimal?) -> String { number(value, locale: .current) }
    static func number(_ value: Decimal?, locale: Locale) -> String {
        guard let value else { return "Unknown" }
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 3
        formatter.roundingMode = .halfUp
        return formatter.string(from: NSDecimalNumber(decimal: value)) ?? input(value)
    }
    /// Exact, ungrouped edit text. Display rounding must never enter persisted data.
    static func input(_ value: Decimal?) -> String { value.map { NSDecimalNumber(decimal: $0).stringValue } ?? "" }
    static func decimal(_ text: String, allowZero: Bool = false) throws -> Decimal {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.range(of: "^[0-9]+(?:\\.[0-9]+)?$", options: .regularExpression) != nil, let value = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")), !value.isNaN, value >= 0, allowZero || value > 0 else { throw DomainError("Enter a valid \(allowZero ? "nonnegative" : "positive") number.") }
        return value
    }
    static func optional(_ text: String) throws -> Decimal? { text.trimmingCharacters(in: .whitespaces).isEmpty ? nil : try decimal(text, allowZero: true) }
    static func date(_ date: Date, zone: String = TimeZone.current.identifier) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: zone); f.dateFormat = "yyyy-MM-dd"; return f.string(from: date) }
    static func time(_ date: Date, zone: String) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: zone); f.dateFormat = "HH:mm"; return f.string(from: date) }
    static func double(_ value: Decimal) -> Double { NSDecimalNumber(decimal: value).doubleValue }
    static func nonempty(_ value: String, field: String) throws -> String { let v = value.trimmingCharacters(in: .whitespacesAndNewlines); guard !v.isEmpty else { throw DomainError("\(field) is required.") }; return v }
}
