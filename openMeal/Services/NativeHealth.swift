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
    func authorize() async throws { try await store().requestAuthorization(toShare: types, read: Set(types.compactMap { $0 as HKObjectType })) }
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
        var desired: [String: (Date, [(HKQuantityTypeIdentifier, Decimal, HKUnit)])] = [:]
        for log in app.state.consumptions where !log.reversed {
            var values: [(HKQuantityTypeIdentifier, Decimal, HKUnit)] = []
            if let value = log.nutrition.values.calories { values.append((.dietaryEnergyConsumed, value, .kilocalorie())) }
            if let value = log.nutrition.values.protein { values.append((.dietaryProtein, value, .gram())) }
            if let value = log.nutrition.values.carbohydrates { values.append((.dietaryCarbohydrates, value, .gram())) }
            if let value = log.nutrition.values.fat { values.append((.dietaryFatTotal, value, .gram())) }
            desired["food-" + log.id] = (log.timestamp, values)
        }
        for log in app.state.water { desired["water-" + log.id] = (log.timestamp, [(.dietaryWater, log.milliliters, .literUnit(with: .milli))]) }
        for measurement in app.state.measurements where measurement.kind == "weight" {
            if let date = try? DateRules.instant(date: measurement.date, time: "12:00", timeZone: app.state.settings.timeZone) { desired["weight-" + measurement.id] = (date, [(.bodyMass, measurement.value, .gramUnit(with: .kilo))]) }
        }
        // Each record uses deterministic HealthKit sync identifiers and a monotonic revision.
        // Metadata is persisted only after a successful HealthKit save. Retry replaces same revisions.
        for (id, record) in desired {
            let fingerprint = try CoreJSON.encoder().encode(["timestamp:\(record.0.timeIntervalSince1970)"] + record.1.map { "\($0.0.rawValue):\(Format.number($0.1))" }).base64EncodedString()
            let previous = app.state.healthSync.first { $0.id == id }
            if previous?.sampleIDs.first == fingerprint { unchanged += 1; continue }
            let revision = (previous?.revision ?? 0) + 1
            var samples: [HKQuantitySample] = []
            for (typeID, value, unit) in record.1 {
                let type = HKQuantityType.quantityType(forIdentifier: typeID)!
                guard hk.authorizationStatus(for: type) == .sharingAuthorized else { continue }
                samples.append(HKQuantitySample(type: type, quantity: HKQuantity(unit: unit, doubleValue: Format.double(value)), start: record.0, end: record.0, metadata: [HKMetadataKeySyncIdentifier: "openmeal.\(id).\(typeID.rawValue)", HKMetadataKeySyncVersion: revision]))
            }
            guard samples.count == record.1.count else { skipped += 1; continue }
            if !samples.isEmpty { try await hk.save(samples) }
            let currentIDs = Set(samples.map { $0.uuid })
            let previousIDs = Set((previous?.sampleIDs.dropFirst().compactMap(UUID.init(uuidString:)) ?? []).filter { !currentIDs.contains($0) })
            if !previousIDs.isEmpty {
                for type in types {
                    let source = HKQuery.predicateForObjects(from: HKSource.default())
                    let objects = HKQuery.predicateForObjects(with: previousIDs)
                    _ = try await hk.deleteObjects(of: type, predicate: NSCompoundPredicate(andPredicateWithSubpredicates: [source, objects]))
                }
            }
            try app.transaction { state in state.healthSync.removeAll { $0.id == id }; state.healthSync.append(.init(id: id, revision: revision, sampleIDs: [fingerprint] + samples.map { $0.uuid.uuidString })) }
            updated += 1
        }
        // Delete only samples created by this application, using its stored sample UUIDs.
        for old in app.state.healthSync where desired[old.id] == nil {
            let ids = old.sampleIDs.dropFirst().compactMap(UUID.init(uuidString:))
            if !ids.isEmpty {
                for type in types {
                    let source = HKQuery.predicateForObjects(from: HKSource.default())
                    let objects = HKQuery.predicateForObjects(with: Set(ids))
                    try await hk.deleteObjects(of: type, predicate: NSCompoundPredicate(andPredicateWithSubpredicates: [source, objects]))
                }
            }
            try app.transaction { $0.healthSync.removeAll { $0.id == old.id } }
        }
        return "Updated \(updated) records; \(unchanged) unchanged; \(skipped) skipped due to write permissions. Health may limit readable data."
    }
}
