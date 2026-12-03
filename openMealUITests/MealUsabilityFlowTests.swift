import XCTest

@MainActor final class MealUsabilityFlowTests: XCTestCase {
    func testLateMealCanBeEatenDirectlyAndDateCorrectedFromMeal() throws {
        let app = try launchReadyMeal()
        app.buttons["previous-day"].tap()
        let home = XCTAttachment(screenshot: app.screenshot()); home.name = "Simple-today-meals"; home.lifetime = .keepAlways; add(home)
        app.staticTexts["Eggs"].firstMatch.tap()
        let eat = app.buttons["meal-eat-minimal-breakfast"]
        XCTAssertTrue(eat.waitForExistence(timeout: 5)); eat.tap()
        XCTAssertTrue(app.navigationBars["Date & amount"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(eat.waitForExistence(timeout: 5), "Cancelling retains ready food")
        eat.tap()
        app.buttons["consumed-date-yesterday"].tap()
        app.buttons["Save meal"].tap()
        XCTAssertFalse(app.staticTexts["operation-error-message"].exists)
        let change = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "change-consumption-date-")).firstMatch
        XCTAssertTrue(change.waitForExistence(timeout: 5)); change.tap()
        app.buttons["consumed-date-today"].tap()
        app.buttons["Save date"].tap()
        XCTAssertTrue(change.waitForExistence(timeout: 5))
        XCTAssertFalse(eat.exists, "A fully eaten meal cannot deduct the same serving again")
        app.tabBars.buttons["Log"].tap()
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "change-consumption-date-")).count, 1)
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Direct-meal-date-correction"; screenshot.lifetime = .keepAlways; add(screenshot)
    }

    func testPartialMealKeepsEatingActionAndActualFoodHistory() throws {
        let app = try launchReadyMeal()
        app.buttons["previous-day"].tap(); app.staticTexts["Eggs"].firstMatch.tap()
        app.buttons["meal-eat-minimal-breakfast"].tap()
        let amount = app.textFields["meal-consumed-portions"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5)); amount.tap()
        let existing = amount.value as? String ?? ""
        amount.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count) + "0.5")
        if app.buttons["Done typing"].firstMatch.exists { app.buttons["Done typing"].firstMatch.tap() }
        app.buttons["Save meal"].tap()
        XCTAssertFalse(app.staticTexts["operation-error-message"].exists)
        XCTAssertTrue(app.buttons["meal-eat-minimal-breakfast"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "change-consumption-date-")).firstMatch.exists)
    }

    private func launchReadyMeal() throws -> XCUIApplication {
        continueAfterFailure = false
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "consumption-date-state", withExtension: "json"))
        let base = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let payload = try XCTUnwrap(base["payload"] as? [String: Any])
        var state = try XCTUnwrap(payload["state"] as? [String: Any])
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Kolkata"))
        let yesterday = try XCTUnwrap(calendar.date(byAdding: .day, value: -1, to: Date()))
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = calendar.timeZone; f.dateFormat = "yyyy-MM-dd"
        var plans = try XCTUnwrap(state["plans"] as? [[String: Any]])
        plans[0]["startDate"] = f.string(from: yesterday); plans[0]["endDate"] = f.string(from: Date()); state["plans"] = plans
        var meals = try XCTUnwrap(state["meals"] as? [[String: Any]])
        meals[0]["date"] = f.string(from: yesterday); meals[0]["status"] = "prepared"; state["meals"] = meals
        state["consumptions"] = []; state["transactions"] = []; state["receipts"] = []
        var batches = try XCTUnwrap(state["batches"] as? [[String: Any]])
        batches[0]["remainingPortions"] = 1; batches[0]["status"] = "available"; state["batches"] = batches
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["OPENMEAL_UI_TEST_STATE"] = String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
        app.launch(); XCTAssertTrue(app.buttons["previous-day"].waitForExistence(timeout: 10)); return app
    }
}
