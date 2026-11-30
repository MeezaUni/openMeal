import XCTest

@MainActor final class PreparationFlowTests: XCTestCase {
    func testOpeningOldCompletedTaskDoesNotChangeItAndExplicitUndoKeepsRow() throws {
        let app = try launchFixture()
        let old = row("old", in: app)
        reveal(old, in: app)
        XCTAssertTrue(old.label.contains("Completed"))
        old.tap()
        XCTAssertTrue(app.buttons["preparation-task-undo"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["preparation-task-complete"].exists)
        XCTAssertFalse(app.staticTexts["Preparation saved"].exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(row("old", in: app).label.contains("Completed"), "Opening and closing must leave old completion unchanged")
        row("old", in: app).tap()
        app.buttons["preparation-task-undo"].tap(); app.buttons["Confirm undo"].tap()
        XCTAssertTrue(app.buttons["preparation-task-complete"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(row("old", in: app).exists)
        XCTAssertTrue(row("old", in: app).label.contains("Pending"))
    }
    func testExplicitCompleteIsRetainedInTodayAndPlanInChronologicalOrder() throws {
        let app = try launchFixture()
        let old = row("old", in: app), pending = row("pending", in: app), past = row("past", in: app)
        reveal(past, in: app); XCTAssertTrue(past.exists, "Retain completed tasks from previous days")
        reveal(pending, in: app)
        XCTAssertLessThan(old.frame.minY, pending.frame.minY)
        pending.tap()
        XCTAssertTrue(app.buttons["preparation-task-complete"].waitForExistence(timeout: 5))
        app.buttons["preparation-task-complete"].tap(); app.buttons["Confirm completion"].tap()
        XCTAssertTrue(app.buttons["preparation-task-undo"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        reveal(pending, in: app); XCTAssertTrue(pending.label.contains("Completed"))
        app.tabBars.buttons["Plan"].tap()
        let plannedOld = row("old", in: app), plannedPending = row("pending", in: app)
        reveal(plannedPending, in: app)
        XCTAssertTrue(plannedOld.exists); XCTAssertTrue(plannedPending.label.contains("Completed"))
        XCTAssertLessThan(plannedOld.frame.minY, plannedPending.frame.minY)
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Completed-preparation-tasks-retained"; screenshot.lifetime = .keepAlways; add(screenshot)
    }
    private func launchFixture() throws -> XCUIApplication {
        continueAfterFailure = false
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "preparation-history-state", withExtension: "json"))
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let payload = try XCTUnwrap(document["payload"] as? [String: Any])
        var fixture = try XCTUnwrap(payload["state"] as? [String: Any])
        let formatter = DateFormatter(); formatter.dateFormat = "yyyy-MM-dd"; formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.timeZone = TimeZone(identifier: "Asia/Kolkata")
        let today = formatter.string(from: Date()), yesterday = formatter.string(from: Date().addingTimeInterval(-86400))
        func task(_ id: String, _ date: String, _ time: String, _ completed: Bool) -> [String: Any] {
            ["id": id, "title": "Synthetic task " + id, "kind": "Custom", "date": date, "time": time, "timeZone": "Asia/Kolkata", "completed": completed]
        }
        fixture["tasks"] = [task("pending", today, "10:00", false), task("old", today, "08:00", true), task("past", yesterday, "07:00", true)]
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["OPENMEAL_UI_TEST_STATE"] = String(decoding: try JSONSerialization.data(withJSONObject: fixture), as: UTF8.self)
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 10))
        return app
    }
    private func row(_ id: String, in app: XCUIApplication) -> XCUIElement { app.descendants(matching: .any).matching(identifier: "preparation-task-" + id).firstMatch }
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<10 { if element.exists && element.isHittable { return }; app.swipeUp() }
        XCTAssertTrue(element.exists)
    }
}
