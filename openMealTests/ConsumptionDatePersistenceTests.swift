import XCTest
import SwiftData
import OpenMealCore
@testable import openMeal

@MainActor final class ConsumptionDatePersistenceTests: XCTestCase {
    func testCorrectionMovesDailyTotalsAndSurvivesRelaunchWithoutChangingFood() throws {
        let container = try AppStore.container(inMemory: true)
        let store = try AppStore(container: container)
        let entered = try DateRules.instant(date: "2026-12-03", time: "08:00", timeZone: "Asia/Kolkata")
        try store.transaction { state in
            try InventoryEngine.logExternal(state: &state, log: .init(id: "late", operationID: "food", timestamp: entered, name: "Late meal", nutrition: .init(values: .init(calories: 420, protein: 30)), external: true), operationID: "food")
        }
        let original = store.state.consumptions[0]
        try store.transaction { try NativeConsumptionDateDraft.save(state: &$0, logID: "late", date: DateRules.instant(date: "2026-12-02", time: "12:00", timeZone: "Asia/Kolkata"), timeZone: "Asia/Kolkata", operationID: "correct") }
        let reopened = try AppStore(container: container)
        let log = try XCTUnwrap(reopened.state.consumptions.first)
        XCTAssertEqual(log.timestamp, original.timestamp)
        XCTAssertEqual(log.nutrition, original.nutrition)
        XCTAssertEqual(log.operationID, original.operationID)
        XCTAssertEqual(log.effectiveDate(timeZone: "UTC"), "2026-12-02")
        XCTAssertEqual(reopened.state.schemaVersion, 3)
        let days = try StatisticsEngine.dailyNutrition(state: reopened.state, from: "2026-12-02", through: "2026-12-03", timeZone: "Asia/Kolkata")
        XCTAssertEqual(days.first(where: { $0.date == "2026-12-02" })?.consumed.values.calories, 420)
        XCTAssertNil(days.first(where: { $0.date == "2026-12-03" })?.consumed.values.calories)
    }

    func testFailedDateSaveKeepsPublishedState() throws {
        let container = try AppStore.container(inMemory: true)
        let initial = try AppStore(container: container)
        try initial.transaction { try InventoryEngine.logExternal(state: &$0, log: .init(id: "food", operationID: "food", name: "Meal", nutrition: .init(values: .init(calories: 100)), external: true), operationID: "food") }
        let store = try AppStore(container: container, saveContext: { _ in throw DomainError("Simulated save failure") })
        let before = store.state
        XCTAssertThrowsError(try store.transaction { try NativeConsumptionDateDraft.save(state: &$0, logID: "food", date: .now, timeZone: "Asia/Kolkata", operationID: "failed") })
        XCTAssertEqual(store.state, before)
        XCTAssertEqual(try AppStore(container: container).state, before)
    }

    func testHealthDateOnlyIntervalUsesReportedDayAndLegacyKeepsInstant() throws {
        let instant = try DateRules.instant(date: "2026-12-03", time: "01:00", timeZone: "UTC")
        var log = ConsumptionLog(operationID: "food", timestamp: instant, name: "Meal", nutrition: .init())
        XCTAssertEqual(try NativeHealth.consumptionInterval(log), DateInterval(start: instant, end: instant))
        log.consumedDate = "2026-12-02"; log.consumedTimeZone = "Asia/Kolkata"
        let interval = try NativeHealth.consumptionInterval(log)
        XCTAssertEqual(Format.date(interval.start, zone: "Asia/Kolkata"), "2026-12-02")
        XCTAssertEqual(Format.date(interval.end, zone: "Asia/Kolkata"), "2026-12-02")
        XCTAssertGreaterThan(interval.duration, 86399)
    }
}
