import XCTest

@MainActor final class ConsumptionDateFlowTests: XCTestCase {
    func testExistingFoodCanUsePlannedDateWithoutRelogging() throws {
        let app = try launchFixture(consumed: true)
        app.tabBars.buttons["Log"].tap()
        let row = app.buttons["consumption-log-late-food"]
        XCTAssertTrue(row.waitForExistence(timeout: 5)); row.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "edit-consumed-date").firstMatch.waitForExistence(timeout: 5))
        app.buttons["use-planned-consumption-date"].tap()
        app.buttons["Cancel"].tap()
        XCTAssertTrue(row.label.contains(today))
        row.tap(); app.buttons["use-planned-consumption-date"].tap(); app.buttons["Save"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains(yesterday))
        XCTAssertEqual(app.buttons.matching(identifier: "consumption-log-late-food").count, 1)
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Corrected-date-eaten"; screenshot.lifetime = .keepAlways; add(screenshot)
    }

    func testLatePreparedConsumptionCanChoosePlannedDayBeforeSaving() throws {
        let app = try launchFixture(consumed: false)
        app.tabBars.buttons["Log"].tap(); app.buttons["Eat prepared food"].tap()
        app.staticTexts["Synthetic ready meal"].firstMatch.tap()
        reveal(app.buttons["use-planned-consumption-date"], in: app)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "batch-consumed-date").firstMatch.exists)
        app.buttons["use-planned-consumption-date"].tap()
        let amount = app.textFields["Consumed portions"]
        reveal(amount, in: app); amount.tap(); amount.typeText("1")
        app.buttons["Done typing"].firstMatch.tap()
        reveal(app.buttons["Log consumed food"], in: app); app.buttons["Log consumed food"].tap(); app.buttons["Confirm consumption"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Eaten " + yesterday)).firstMatch.waitForExistence(timeout: 5))
    }

    private var today: String { day(Date()) }
    private var yesterday: String { day(Date().addingTimeInterval(-86400)) }
    private func day(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "Asia/Kolkata"); f.dateFormat = "yyyy-MM-dd"; return f.string(from: date)
    }
    private func launchFixture(consumed: Bool) throws -> XCUIApplication {
        continueAfterFailure = false
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "preparation-history-state", withExtension: "json"))
        let base = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let payload = try XCTUnwrap(base["payload"] as? [String: Any])
        var state = try XCTUnwrap(payload["state"] as? [String: Any])
        let cookingURL = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "cooking-fixture", withExtension: "json"))
        let cooking = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: cookingURL)) as? [String: Any])
        let planPayload = try XCTUnwrap(cooking["payload"] as? [String: Any])
        var plan = try XCTUnwrap(planPayload["plan"] as? [String: Any]); plan["startDate"] = yesterday; plan["endDate"] = today
        state["plans"] = [plan]; state["ingredients"] = planPayload["ingredients"]; state["recipes"] = planPayload["recipes"]; state["tasks"] = []
        var meals = try XCTUnwrap(planPayload["meals"] as? [[String: Any]])
        meals[0]["date"] = yesterday; meals[0]["batchID"] = "ready"; meals[0]["status"] = consumed ? "consumed" : "prepared"
        state["meals"] = meals
        let mealID = try XCTUnwrap(meals[0]["id"] as? String)
        let recipe = try XCTUnwrap((planPayload["recipes"] as? [[String: Any]])?.first)
        state["batches"] = [["id": "ready", "name": "Synthetic ready meal", "recipeSnapshot": recipe, "actualIngredients": [], "preparedAt": "2026-12-01T12:00:00Z", "originalPortions": 1, "remainingPortions": consumed ? 0 : 1, "unit": "g", "nutrition": ["values": ["calories": 420, "protein": 30], "warnings": []], "storage": "Refrigerator", "status": "available", "mealID": mealID]]
        if consumed {
            state["consumptions"] = [["id": "late-food", "operationID": "late-food-op", "timestamp": ISO8601DateFormatter().string(from: Date()), "name": "Synthetic late meal", "mealID": mealID, "batchID": "ready", "portions": 1, "nutrition": ["values": ["calories": 420, "protein": 30], "warnings": []], "ingredientsSnapshot": [], "external": false, "reversed": false]]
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
