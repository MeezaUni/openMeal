import XCTest

@MainActor final class CookingReplacementFlowTests: XCTestCase {
    func testCancelAndConfirmReplacementKeepRecipeAndOriginalStockUnchanged() throws {
        continueAfterFailure = false
        executionTimeAllowance = 240
        let app = try launchFixture()
        app.tabBars.buttons["Plan"].tap(); app.buttons["Recipes"].tap()
        app.staticTexts["Eggs"].firstMatch.tap()
        reveal(app.buttons["Start cooking"], in: app); app.buttons["Start cooking"].tap()
        let replace = app.buttons["cooking-replace-minimal-eggs-line-0"]
        XCTAssertTrue(replace.waitForExistence(timeout: 5)); replace.tap()
        chooseMilk(in: app)
        let quantity = app.textFields["cooking-replacement-quantity"]
        XCTAssertTrue(["", "Actual replacement quantity"].contains(quantity.value as? String ?? ""), "Do not assume a count-to-volume replacement quantity")
        quantity.tap(); quantity.typeText("50")
        app.buttons["Done typing"].firstMatch.tap()
        app.buttons["cooking-replacement-cancel"].tap()
        XCTAssertTrue(app.textFields["Actual quantity for Eggs"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["Actual quantity for Eggs"].value as? String, "2")
        replace.tap(); chooseMilk(in: app)
        let empty = app.textFields["cooking-replacement-quantity"]
        empty.tap(); empty.typeText("50")
        app.buttons["Done typing"].firstMatch.tap()
        app.buttons["cooking-replacement-save"].tap()
        let actual = app.textFields["Actual quantity for Milk"]
        XCTAssertTrue(actual.waitForExistence(timeout: 5)); XCTAssertEqual(actual.value as? String, "50")
        let stock = app.staticTexts["cooking-stock-minimal-eggs-line-0"]
        XCTAssertTrue(stock.label.contains("500 ml in stock"))
        let calories = app.descendants(matching: .any).matching(identifier: "cooking-actual-nutrition").firstMatch
        reveal(calories, in: app); XCTAssertTrue(calories.label.contains("Calories: 30 kcal"))
        reveal(app.buttons["Commit preparation"], in: app); app.buttons["Commit preparation"].tap()
        app.buttons["Save preparation"].tap()
        XCTAssertTrue(app.staticTexts["Preparation saved"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        reveal(app.buttons["Start cooking"], in: app); app.buttons["Start cooking"].tap()
        XCTAssertTrue(app.textFields["Actual quantity for Eggs"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["Actual quantity for Eggs"].value as? String, "2", "A new session must still use the original saved recipe")
        app.buttons["Close"].tap()
        app.tabBars.buttons["Pantry"].tap(); app.staticTexts["Eggs"].firstMatch.tap()
        let eggs = app.descendants(matching: .any).matching(identifier: "pantry-lot-ui-eggs-lot").firstMatch
        reveal(eggs, in: app); XCTAssertEqual(eggs.value as? String, "6 count, exact")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.staticTexts["Milk"].firstMatch.tap()
        let milk = app.descendants(matching: .any).matching(identifier: "pantry-lot-ui-milk-lot").firstMatch
        reveal(milk, in: app); XCTAssertEqual(milk.value as? String, "450 ml, exact")
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Cooking-session-replacement-stock"; screenshot.lifetime = .keepAlways; add(screenshot)
    }

    private func chooseMilk(in app: XCUIApplication) {
        let picker = app.buttons["cooking-replacement-ingredient"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5)); picker.tap()
        app.buttons["Milk"].tap()
        XCTAssertTrue(app.textFields["cooking-replacement-quantity"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["cooking-replacement-save"].isEnabled)
    }

    private func launchFixture() throws -> XCUIApplication {
        func document(_ name: String) throws -> [String: Any] {
            let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "json"))
            return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        }
        let meal = try document("cooking-fixture")
        var pantry = try document("pantry-fixture")
        var payload = try XCTUnwrap(pantry["payload"] as? [String: Any])
        var ingredients = try XCTUnwrap(payload["ingredients"] as? [[String: Any]])
        var milk = try XCTUnwrap(ingredients.first)
        milk["id"] = "milk"; milk["name"] = "Milk"; milk["defaultUnit"] = "ml"; milk["referenceUnit"] = "ml"; milk["basis"] = "asSold"
        milk["nutrition"] = ["calories": 60, "protein": 4, "carbohydrates": 5, "fat": 3]
        milk["source"] = "Synthetic milk label"; ingredients.append(milk)
        var lots = try XCTUnwrap(payload["lots"] as? [[String: Any]])
        var milkLot = try XCTUnwrap(lots.first)
        milkLot["id"] = "ui-milk-lot"; milkLot["ingredientID"] = "milk"; milkLot["unit"] = "ml"; milkLot["originalQuantity"] = 500; milkLot["remainingQuantity"] = 500
        lots.append(milkLot); payload["ingredients"] = ingredients; payload["lots"] = lots; pantry["payload"] = payload
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["OPENMEAL_UI_TEST_DOCUMENT"] = String(decoding: try JSONSerialization.data(withJSONObject: meal), as: UTF8.self)
        app.launchEnvironment["OPENMEAL_UI_TEST_PANTRY"] = String(decoding: try JSONSerialization.data(withJSONObject: pantry), as: UTF8.self)
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Plan"].waitForExistence(timeout: 10))
        return app
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<14 {
            if element.exists && element.isHittable { return }
            let above = element.exists && element.frame.height > 0 && element.frame.midY < app.frame.midY
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: above ? 0.4 : 0.65))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: above ? 0.65 : 0.4))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(element.isHittable)
    }
}
