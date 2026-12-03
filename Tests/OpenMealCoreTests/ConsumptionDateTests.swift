import Foundation
import XCTest
@testable import OpenMealCore

final class ConsumptionDateTests: XCTestCase {
    private func prepared(meal: Bool = false) throws -> StoreState {
        var state = StoreState()
        state.ingredients = [.init(id: "rice", name: "Rice", nutrition: .init(calories: 100, protein: 23), source: "Synthetic arithmetic fixture")]
        state.lots = [.init(id: "lot", ingredientID: "rice", originalQuantity: 500, remainingQuantity: 500, confidence: .exact)]
        let lines = [RecipeIngredient(id: "line", ingredientID: "rice", quantity: 100)]
        let recipe = Recipe(id: "recipe", name: "Rice", servings: 4, ingredients: lines)
        state.recipes = [recipe]
        if meal {
            state.plans = [.init(id: "plan", name: "Plan", startDate: "2026-12-01", endDate: "2026-12-07")]
            state.meals = [.init(id: "meal", planID: "plan", recipeID: "recipe", name: "Meal", date: "2026-12-02", time: "12:00")]
        }
        try InventoryEngine.prepare(state: &state, batch: .init(id: "parent", name: "Cooked rice", recipeSnapshot: recipe, actualIngredients: lines, originalPortions: 4, remainingPortions: 4, preparedQuantity: 400, remainingQuantity: 400, mealID: meal ? "meal" : nil), operationID: "prepare")
        return state
    }
    private func lateLog() throws -> ConsumptionLog {
        let log = ConsumptionLog(id: "late", operationID: "eat", timestamp: try DateRules.instant(date: "2026-12-03", time: "08:00", timeZone: "Asia/Kolkata"), name: "Late recorded meal", nutrition: .init(values: .init(calories: 100, protein: 12)), external: true)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: CoreJSON.encoder().encode(log)) as? [String: Any])
        object["consumedDate"] = "2026-12-02"
        object["consumedTimeZone"] = "Asia/Kolkata"
        return try CoreJSON.decoder().decode(ConsumptionLog.self, from: JSONSerialization.data(withJSONObject: object))
    }
    func testLateRecordedConsumptionGroupsUnderEatenDayInStatisticsAndContext() throws {
        var state = StoreState()
        try InventoryEngine.logExternal(state: &state, log: lateLog(), operationID: "eat")
        let days = try StatisticsEngine.dailyNutrition(state: state, from: "2026-12-02", through: "2026-12-03", timeZone: "Asia/Kolkata")
        XCTAssertEqual(days.map(\.date), ["2026-12-02"])
        XCTAssertEqual(days.first?.consumed.values.calories, 100)
        let data = try DocumentExporter.weeklyContext(state: state, from: "2026-12-02", through: "2026-12-02", privacy: .init())
        let context = try XCTUnwrap(CoreJSON.decoder().decode(DocumentEnvelope.self, from: data).payload.context)
        XCTAssertEqual(context.consumptions.map(\.id), ["late"])
        XCTAssertEqual(context.nutritionSummary.values.protein, 12)
    }

    func testDateCorrectionPreservesAccountingAndSupportsRetryThenOriginalReversal() throws {
        var state = try prepared(meal: true)
        try InventoryEngine.consume(state: &state, batchID: "parent", portions: 1, mealID: "meal", operationID: "eat")
        let log = try XCTUnwrap(state.consumptions.first), before = state
        try InventoryEngine.correctConsumptionDate(state: &state, consumptionID: log.id, date: "2026-12-02", timeZone: "Asia/Kolkata", operationID: "correct-date")
        var expected = log; expected.consumedDate = "2026-12-02"; expected.consumedTimeZone = "Asia/Kolkata"
        XCTAssertEqual(state.consumptions, [expected])
        XCTAssertEqual(state.lots, before.lots); XCTAssertEqual(state.batches, before.batches); XCTAssertEqual(state.meals, before.meals)
        XCTAssertEqual(state.transactions.dropLast(), before.transactions[...])
        let audit = try XCTUnwrap(state.transactions.last)
        XCTAssertEqual(audit.kind, .adjustment); XCTAssertEqual(audit.quantity, 0)
        XCTAssertTrue(audit.reason.contains(log.id)); XCTAssertTrue(audit.reason.contains("2026-12-02")); XCTAssertTrue(audit.reason.contains("recorded timestamp"))
        XCTAssertNil(state.receipts.last?.undo)
        XCTAssertEqual(state.schemaVersion, 3)
        state = try DocumentExporter.restore(data: DocumentExporter.backup(state: state))
        let corrected = state
        try InventoryEngine.correctConsumptionDate(state: &state, consumptionID: log.id, date: "2026-12-02", timeZone: "Asia/Kolkata", operationID: "correct-date")
        XCTAssertEqual(state, corrected)
        XCTAssertThrowsError(try InventoryEngine.correctConsumptionDate(state: &state, consumptionID: log.id, date: "2026-12-03", timeZone: "Asia/Kolkata", operationID: "correct-date"))
        XCTAssertEqual(state, corrected)
        XCTAssertThrowsError(try InventoryEngine.reverse(state: &state, operationID: "correct-date", reversalID: "undo-correction"))
        XCTAssertEqual(state, corrected)
        try InventoryEngine.correctConsumptionDate(state: &state, consumptionID: log.id, date: "2026-12-01", timeZone: "UTC", operationID: "correct-again")
        XCTAssertEqual(state.consumptions.first?.consumedDate, "2026-12-01")
        XCTAssertTrue(state.transactions.last?.reason.contains("2026-12-02 [Asia/Kolkata]") == true)
        try InventoryEngine.reverse(state: &state, operationID: "eat", reversalID: "undo-eat")
        XCTAssertTrue(state.consumptions[0].reversed)
        XCTAssertEqual(state.batches.first?.remainingQuantity, 400)
        let reversed = state
        XCTAssertThrowsError(try InventoryEngine.correctConsumptionDate(state: &state, consumptionID: log.id, date: "2026-12-02", timeZone: "UTC", operationID: "after-undo"))
        XCTAssertEqual(state, reversed)
        try InventoryEngine.reverse(state: &state, operationID: "prepare", reversalID: "undo-prepare")
        XCTAssertTrue(state.batches.isEmpty)
        try PlanImporter.validateState(state)
        XCTAssertEqual(try DocumentExporter.restore(data: DocumentExporter.backup(state: state)), state)
    }

    func testDateAwarePortionsAndWeightUseChosenDayWithoutChangingRecordedTime() throws {
        for weighed in [false, true] {
            var state = try prepared()
            let earliest = Date.now
            if weighed {
                try InventoryEngine.consumeWeight(state: &state, batchID: "parent", quantity: 100, operationID: "eat", consumedDate: "2026-12-02", consumedTimeZone: "Asia/Kolkata")
            } else {
                try InventoryEngine.consume(state: &state, batchID: "parent", portions: 1, mealID: nil, operationID: "eat", consumedDate: "2026-12-02", consumedTimeZone: "Asia/Kolkata")
            }
            let log = try XCTUnwrap(state.consumptions.first)
            XCTAssertGreaterThanOrEqual(log.timestamp, earliest); XCTAssertLessThanOrEqual(log.timestamp, .now)
            XCTAssertEqual(log.effectiveDate(timeZone: "Pacific/Kiritimati"), "2026-12-02")
            XCTAssertEqual(log.effectiveDate(timeZone: "America/Los_Angeles"), "2026-12-02")
            XCTAssertEqual(state.schemaVersion, 3)
            XCTAssertEqual(log.nutrition.values.protein, Decimal(string: "5.75"))
            XCTAssertEqual(state.batches.first?.remainingQuantity, 300)
            let saved = state
            if weighed {
                try InventoryEngine.consumeWeight(state: &state, batchID: "parent", quantity: 100, operationID: "eat", consumedDate: "2026-12-02", consumedTimeZone: "Asia/Kolkata")
                XCTAssertThrowsError(try InventoryEngine.consumeWeight(state: &state, batchID: "parent", quantity: 100, operationID: "eat", consumedDate: "2026-12-03", consumedTimeZone: "Asia/Kolkata"))
            } else {
                try InventoryEngine.consume(state: &state, batchID: "parent", portions: 1, mealID: nil, operationID: "eat", consumedDate: "2026-12-02", consumedTimeZone: "Asia/Kolkata")
                XCTAssertThrowsError(try InventoryEngine.consume(state: &state, batchID: "parent", portions: 1, mealID: nil, operationID: "eat", consumedDate: "2026-12-03", consumedTimeZone: "Asia/Kolkata"))
            }
            XCTAssertEqual(state, saved)
        }
    }

    func testLegacyTimestampGroupingOmittedEncodingAndFingerprintsRemainStable() throws {
        var state = StoreState()
        let log = ConsumptionLog(id: "legacy", operationID: "legacy-eat", timestamp: try DateRules.instant(date: "2026-12-03", time: "01:00", timeZone: "UTC"), name: "Legacy", nutrition: .init(), external: true)
        let encoded = try CoreJSON.encoder().encode(log)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        XCTAssertNil(object["consumedDate"]); XCTAssertNil(object["consumedTimeZone"])
        XCTAssertEqual(try CoreJSON.encoder().encode(CoreJSON.decoder().decode(ConsumptionLog.self, from: encoded)), encoded)
        XCTAssertEqual(log.effectiveDate(timeZone: "Asia/Kolkata"), "2026-12-03")
        XCTAssertEqual(log.effectiveDate(timeZone: "America/Los_Angeles"), "2026-12-02")
        try InventoryEngine.logExternal(state: &state, log: log, operationID: "legacy-eat")
        XCTAssertEqual(state.schemaVersion, 1); XCTAssertEqual(PlanImporter.minimumReaderVersion(for: state), 1)
        XCTAssertEqual(try StatisticsEngine.dailyNutrition(state: state, from: "2026-12-02", through: "2026-12-03", timeZone: "America/Los_Angeles").map(\.date), ["2026-12-02"])
        for weighed in [false, true] {
            var prepared = try prepared()
            let expected = try InventoryEngine.fingerprint(weighed ? "consumeWeight" : "consume", ["parent", "1", ""])
            if weighed { try InventoryEngine.consumeWeight(state: &prepared, batchID: "parent", quantity: 1, operationID: "eat") }
            else { try InventoryEngine.consume(state: &prepared, batchID: "parent", portions: 1, mealID: nil, operationID: "eat") }
            XCTAssertEqual(prepared.receipts.last?.fingerprint, expected)
            prepared = try DocumentExporter.restore(data: DocumentExporter.backup(state: prepared))
            let saved = prepared
            if weighed { try InventoryEngine.consumeWeight(state: &prepared, batchID: "parent", quantity: 1, operationID: "eat", consumedDate: nil, consumedTimeZone: nil) }
            else { try InventoryEngine.consume(state: &prepared, batchID: "parent", portions: 1, mealID: nil, operationID: "eat", consumedDate: nil, consumedTimeZone: nil) }
            XCTAssertEqual(prepared, saved)
        }
    }

    func testInvalidDatesZonesAndUnpairedFieldsRejectAtomically() throws {
        var state = try prepared()
        let before = state
        for (date, zone): (String?, String?) in [("2026-02-29", "UTC"), ("2026-12-32", "UTC"), ("2026-2-02", "UTC"), ("2026-12-02", "Not/AZone"), ("2026-12-02", "GMT+0530"), ("2026-12-02", nil), (nil, "UTC")] {
            XCTAssertThrowsError(try InventoryEngine.consume(state: &state, batchID: "parent", portions: 1, mealID: nil, operationID: "invalid", consumedDate: date, consumedTimeZone: zone))
            XCTAssertThrowsError(try InventoryEngine.consumeWeight(state: &state, batchID: "parent", quantity: 100, operationID: "invalid", consumedDate: date, consumedTimeZone: zone))
            var log = try lateLog(); log.consumedDate = date; log.consumedTimeZone = zone
            XCTAssertThrowsError(try InventoryEngine.logExternal(state: &state, log: log, operationID: "eat"))
            XCTAssertEqual(state, before)
        }
        try InventoryEngine.consume(state: &state, batchID: "parent", portions: 1, mealID: nil, operationID: "eat")
        let consumed = state, id = state.consumptions[0].id
        XCTAssertThrowsError(try InventoryEngine.correctConsumptionDate(state: &state, consumptionID: id, date: "2026-02-29", timeZone: "UTC", operationID: "invalid"))
        XCTAssertThrowsError(try InventoryEngine.correctConsumptionDate(state: &state, consumptionID: "missing", date: "2026-12-02", timeZone: "UTC", operationID: "invalid"))
        XCTAssertEqual(state, consumed)
        try InventoryEngine.correctConsumptionDate(state: &state, consumptionID: id, date: "2028-02-29", timeZone: "UTC", operationID: "leap")
    }

    func testBackupAndContextRequireReaderThreeAndProtectStoreVersion() throws {
        var state = StoreState()
        try InventoryEngine.logExternal(state: &state, log: lateLog(), operationID: "eat")
        let backup = try DocumentExporter.backup(state: state)
        let document = try CoreJSON.decoder().decode(DocumentEnvelope.self, from: backup)
        XCTAssertEqual(document.compatibility.minimumReaderVersion, 3)
        XCTAssertEqual(document.payload.state?.schemaVersion, 3)
        XCTAssertEqual(try DocumentExporter.restore(data: backup), state)
        XCTAssertEqual(PlanImporter.minimumReaderVersion(for: state), 3)
        for reader in [1, 2, 4] {
            var invalid = document; invalid.compatibility.minimumReaderVersion = reader
            XCTAssertThrowsError(try DocumentExporter.restore(data: CoreJSON.encoder().encode(invalid)))
        }
        var downgraded = state; downgraded.schemaVersion = 2
        XCTAssertThrowsError(try PlanImporter.validateState(downgraded))
        let contextData = try DocumentExporter.weeklyContext(state: state, from: "2026-12-02", through: "2026-12-02", privacy: .init())
        let context = try PlanImporter.decode(contextData)
        XCTAssertEqual(context.compatibility.minimumReaderVersion, 3)
        var invalidContext = context; invalidContext.compatibility.minimumReaderVersion = 2
        XCTAssertThrowsError(try PlanImporter.decode(CoreJSON.encoder().encode(invalidContext)))
        var legacy = StoreState(); legacy.schemaVersion = 2
        let legacyBackup = try DocumentExporter.backup(state: legacy)
        XCTAssertEqual(try CoreJSON.decoder().decode(DocumentEnvelope.self, from: legacyBackup).compatibility.minimumReaderVersion, 2)
        XCTAssertEqual(try DocumentExporter.restore(data: legacyBackup), legacy)
    }

    func testPublicDatedConsumptionBackupRestoresAndRetainsDurableReceipt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("examples/workflows/dated-consumption-backup.json"))
        var state = try DocumentExporter.restore(data: data)
        let before = state, log = try XCTUnwrap(state.consumptions.first)
        XCTAssertEqual(state.schemaVersion, 3)
        XCTAssertEqual(log.effectiveDate(timeZone: "Asia/Kolkata"), "2026-12-02")
        XCTAssertEqual(DateRules.dateString(log.timestamp, timeZone: "Asia/Kolkata"), "2026-12-03")
        try InventoryEngine.logExternal(state: &state, log: log, operationID: log.operationID)
        XCTAssertEqual(state, before)
        XCTAssertEqual(try DocumentExporter.restore(data: DocumentExporter.backup(state: state)), state)
    }
}
