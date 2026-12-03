import XCTest

@MainActor final class ConsumptionDateFlowTests: XCTestCase {
    func testExistingFoodCanUsePlannedDateWithoutRelogging() throws {
        let app = try launchFixture(consumed: true)
        app.tabBars.buttons["Log"].tap()
        let change = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "change-consumption-date-")).firstMatch
        XCTAssertTrue(change.waitForExistence(timeout: 5)); change.tap()
        app.buttons["choose-consumed-date"].tap()
        XCTAssertTrue(app.datePickers["edit-consumed-date"].waitForExistence(timeout: 5))
        app.buttons["use-planned-consumption-date"].tap()
        app.buttons["Cancel"].tap()
        let date = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "consumption-date-")).firstMatch
        XCTAssertEqual(date.value as? String, today)
        change.tap(); app.buttons["consumed-date-yesterday"].tap(); app.buttons["Save date"].tap()
        XCTAssertTrue(change.waitForExistence(timeout: 5))
        XCTAssertEqual(date.value as? String, yesterday)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "change-consumption-date-")).count, 1)
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Corrected-date-eaten"; screenshot.lifetime = .keepAlways; add(screenshot)
    }

    func testLatePreparedConsumptionCanChoosePlannedDayBeforeSaving() throws {
        let app = try launchFixture(consumed: false)
        app.tabBars.buttons["Log"].tap(); app.buttons["Eat prepared food"].tap()
        app.staticTexts["Synthetic ready meal"].firstMatch.tap()
        reveal(app.buttons["batch-eat"], in: app); app.buttons["batch-eat"].tap()
        app.buttons["use-planned-consumption-date"].tap()
        let amount = app.textFields["meal-consumed-portions"]
        reveal(amount, in: app)
        XCTAssertEqual(amount.value as? String, "1")
        app.buttons["Save meal"].tap()
        XCTAssertFalse(app.staticTexts["operation-error-message"].exists)
        app.navigationBars["Synthetic ready meal"].buttons["Prepared food"].tap()
        XCTAssertTrue(app.navigationBars["Prepared food"].waitForExistence(timeout: 5))
        app.navigationBars["Prepared food"].buttons["Log"].tap()
        let savedDate = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "consumption-date-")).firstMatch
        XCTAssertTrue(savedDate.waitForExistence(timeout: 5)); XCTAssertEqual(savedDate.value as? String, yesterday)

    }

    private var today: String { day(Date()) }
    private var yesterday: String { day(Date().addingTimeInterval(-86400)) }
    private func day(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "Asia/Kolkata"); f.dateFormat = "yyyy-MM-dd"; return f.string(from: date)
    }
    private func launchFixture(consumed: Bool) throws -> XCUIApplication {
        continueAfterFailure = false
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "consumption-date-state", withExtension: "json"))
        let base = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let payload = try XCTUnwrap(base["payload"] as? [String: Any])
        var state = try XCTUnwrap(payload["state"] as? [String: Any])
        var plans = try XCTUnwrap(state["plans"] as? [[String: Any]])
        plans[0]["startDate"] = yesterday; plans[0]["endDate"] = today; state["plans"] = plans
        var meals = try XCTUnwrap(state["meals"] as? [[String: Any]])
        meals[0]["date"] = yesterday; state["meals"] = meals
        if consumed {
            var logs = try XCTUnwrap(state["consumptions"] as? [[String: Any]])
            logs[0]["timestamp"] = ISO8601DateFormatter().string(from: Date()); state["consumptions"] = logs
        } else {
            // Start from the same synthetic prepared food before its eating operation.
            state["consumptions"] = []; state["transactions"] = []; state["receipts"] = []
            var batches = try XCTUnwrap(state["batches"] as? [[String: Any]])
            batches[0]["remainingPortions"] = 1; batches[0]["status"] = "available"; state["batches"] = batches
            meals[0]["status"] = "prepared"; state["meals"] = meals
        }
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["OPENMEAL_UI_TEST_STATE"] = String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
        app.launch(); XCTAssertTrue(app.tabBars.buttons["Log"].waitForExistence(timeout: 10))
        return app
    }
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 { if element.exists && element.isHittable { return }; app.swipeUp() }
        XCTAssertTrue(element.isHittable)
    }
}
