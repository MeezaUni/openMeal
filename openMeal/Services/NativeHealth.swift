import Foundation
import HealthKit
import OpenMealCore

@MainActor final class NativeHealth {
    static let shared = NativeHealth()
    // Compile-time opt-in is generated only by the verified provisioning workflow.
    static var isCapabilityEnabled: Bool {
        #if OPENMEAL_HEALTHKIT
        return HKHealthStore.isHealthDataAvailable()
        #else
        return false
        #endif
    }
    private var health: HKHealthStore?
    private func store() throws -> HKHealthStore {
        guard Self.isCapabilityEnabled else { throw DomainError("HealthKit is unavailable in this build.") }
        if let health { return health }; let instance = HKHealthStore(); health = instance; return instance
    }
    private var types: Set<HKSampleType> {
        Set([HKQuantityType.quantityType(forIdentifier: .bodyMass)!, HKQuantityType.quantityType(forIdentifier: .dietaryEnergyConsumed)!, HKQuantityType.quantityType(forIdentifier: .dietaryProtein)!, HKQuantityType.quantityType(forIdentifier: .dietaryCarbohydrates)!, HKQuantityType.quantityType(forIdentifier: .dietaryFatTotal)!, HKQuantityType.quantityType(forIdentifier: .dietaryWater)!])
    }
    func authorize() async throws {
        try await store().requestAuthorization(toShare: types, read: [])
    }
    func authorizeWeightRead() async throws {
        let bodyMass = HKQuantityType.quantityType(forIdentifier: .bodyMass)!
        try await store().requestAuthorization(toShare: [], read: [bodyMass])
    }
    func latestWeight() async throws -> (date: Date, kilograms: Double)? {
        let hk = try store()
        let type = HKQuantityType.quantityType(forIdentifier: .bodyMass)!
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { _, samples, error in
                if let error { continuation.resume(throwing: error) }
                else if let sample = samples?.first as? HKQuantitySample { continuation.resume(returning: (sample.endDate, sample.quantity.doubleValue(for: .gramUnit(with: .kilo)))) }
                else { continuation.resume(returning: nil) }
            }
            hk.execute(query)
        }
    }
    func sync(store app: AppStore) async throws -> String {
        guard app.state.settings.healthEnabled else { throw DomainError("Save Apple Health as enabled before syncing.") }
        let hk = try store()
        var updated = 0, unchanged = 0, skipped = 0
        var desired: [String: (DateInterval, [(HKQuantityTypeIdentifier, Decimal, HKUnit)])] = [:]
        for log in app.state.consumptions where !log.reversed {
            var values: [(HKQuantityTypeIdentifier, Decimal, HKUnit)] = []
            if let value = log.nutrition.values.calories { values.append((.dietaryEnergyConsumed, value, .kilocalorie())) }
            if let value = log.nutrition.values.protein { values.append((.dietaryProtein, value, .gram())) }
            if let value = log.nutrition.values.carbohydrates { values.append((.dietaryCarbohydrates, value, .gram())) }
            if let value = log.nutrition.values.fat { values.append((.dietaryFatTotal, value, .gram())) }
            desired["food-" + log.id] = (try Self.consumptionInterval(log), values)
        }
        for log in app.state.water { desired["water-" + log.id] = (DateInterval(start: log.timestamp, end: log.timestamp), [(.dietaryWater, log.milliliters, .literUnit(with: .milli))]) }
        for measurement in app.state.measurements where measurement.kind == "weight" {
            if let date = try? DateRules.instant(date: measurement.date, time: "12:00", timeZone: app.state.settings.timeZone) { desired["weight-" + measurement.id] = (DateInterval(start: date, end: date), [(.bodyMass, measurement.value, .gramUnit(with: .kilo))]) }
        }
        // Each record uses deterministic HealthKit sync identifiers and a monotonic revision.
        // Metadata is persisted only after a successful HealthKit save. Retry replaces same revisions.
        for (id, record) in desired {
            let dates = ["timestamp:\(record.0.start.timeIntervalSince1970)"] + (record.0.duration == 0 ? [] : ["end:\(record.0.end.timeIntervalSince1970)"])
            let fingerprint = try CoreJSON.encoder().encode(dates + record.1.map { "\($0.0.rawValue):\(Format.input($0.1))" }).base64EncodedString()
            let previous = app.state.healthSync.first { $0.id == id }
            if previous?.sampleIDs.first == fingerprint { unchanged += 1; continue }
            let revision = (previous?.revision ?? 0) + 1
            var samples: [HKQuantitySample] = []
            for (typeID, value, unit) in record.1 {
                let type = HKQuantityType.quantityType(forIdentifier: typeID)!
                guard hk.authorizationStatus(for: type) == .sharingAuthorized else { continue }
                samples.append(HKQuantitySample(type: type, quantity: HKQuantity(unit: unit, doubleValue: Format.double(value)), start: record.0.start, end: record.0.end, metadata: [HKMetadataKeySyncIdentifier: "openmeal.\(id).\(typeID.rawValue)", HKMetadataKeySyncVersion: revision]))
            }
            guard samples.count == record.1.count else { skipped += 1; continue }
            if !samples.isEmpty { try await hk.save(samples) }
            let retainedTypes = Set(record.1.map { $0.0.rawValue })
            // A retried save may be deduplicated by HealthKit, retaining a different UUID
            // from this process's object. Delete omitted types by exact stable sync ID.
            // Retained types are replaced only through the same sync ID and version.
            let previousTypes = Self.fingerprintTypes(previous?.sampleIDs.first)
            for type in types where !retainedTypes.contains(type.identifier) {
                guard hk.authorizationStatus(for: type) == .sharingAuthorized else {
                    if previousTypes.contains(type.identifier) { throw DomainError("A removed Health value could not be deleted because its write permission was revoked. Reauthorize it or manage that record in Health, then retry.") }
                    continue
                }
                _ = try await hk.deleteObjects(of: type, predicate: Self.ownedSamplePredicate(recordID: id, typeID: type.identifier))
            }
            try app.transaction { state in state.healthSync.removeAll { $0.id == id }; state.healthSync.append(.init(id: id, revision: revision, sampleIDs: [fingerprint] + samples.map { $0.uuid.uuidString })) }
            updated += 1
        }
        // Whole-record deletion also survives deduplicated retry UUIDs.
        for old in app.state.healthSync where desired[old.id] == nil {
            let previousTypes = Self.fingerprintTypes(old.sampleIDs.first)
            for type in types {
                guard hk.authorizationStatus(for: type) == .sharingAuthorized else {
                    if previousTypes.contains(type.identifier) { throw DomainError("An owned Health record could not be removed because its write permission was revoked. Reauthorize it or manage the record in Health, then retry.") }
                    continue
                }
                _ = try await hk.deleteObjects(of: type, predicate: Self.ownedSamplePredicate(recordID: old.id, typeID: type.identifier))
            }
            try app.transaction { $0.healthSync.removeAll { $0.id == old.id } }
        }
        return "Updated \(updated) records; \(unchanged) unchanged; \(skipped) skipped due to write permissions. Health may limit readable data."
    }
    // A date-only correction describes a day, not a measured time of eating.
    static func consumptionInterval(_ log: ConsumptionLog) throws -> DateInterval {
        guard let day = log.consumedDate, let zone = log.consumedTimeZone else { return DateInterval(start: log.timestamp, end: log.timestamp) }
        let noon = try DateRules.instant(date: day, time: "12:00", timeZone: zone)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone) ?? .current
        let start = calendar.startOfDay(for: noon)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { throw DomainError("Cannot determine the eaten day's end.") }
        return DateInterval(start: start, end: end.addingTimeInterval(-0.001))
    }
    private static func ownedSamplePredicate(recordID: String, typeID: String) -> NSPredicate {
        let source = HKQuery.predicateForObjects(from: HKSource.default())
        let sync = HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: ["openmeal.\(recordID).\(typeID)"])
        return NSCompoundPredicate(andPredicateWithSubpredicates: [source, sync])
    }
    private static func fingerprintTypes(_ fingerprint: String?) -> Set<String> {
        guard let fingerprint, let data = Data(base64Encoded: fingerprint), let fields = try? CoreJSON.decoder().decode([String].self, from: data) else { return [] }
        return Set(fields.compactMap { $0.hasPrefix("timestamp:") || $0.hasPrefix("end:") ? nil : $0.split(separator: ":", maxSplits: 1).first.map(String.init) })
    }
}
