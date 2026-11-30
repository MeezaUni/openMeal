import XCTest

@MainActor final class FlowTests: XCTestCase {
    func testPantryImportRefreshesPreviouslyVisibleStockAndMatchesIngredientDetail() throws {
        continueAfterFailure = false
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "active-pantry-fixture", withExtension: "json"))
        let data = try Data(contentsOf: url)
        var catalogue = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let payload = try XCTUnwrap(catalogue["payload"] as? [String: Any])
        catalogue["documentType"] = "ingredientCatalogue"; catalogue["documentID"] = "ui-stock-catalogue"
        catalogue["payload"] = ["ingredients": try XCTUnwrap(payload["ingredients"])]
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["OPENMEAL_UI_TEST_DOCUMENT"] = String(decoding: try JSONSerialization.data(withJSONObject: catalogue), as: UTF8.self)
        app.launchEnvironment["OPENMEAL_UI_TEST_PREVIEW"] = String(decoding: data, as: UTF8.self)
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Pantry"].waitForExistence(timeout: 10)); app.tabBars.buttons["Pantry"].tap()
        let listStock = app.staticTexts["pantry-stock-om-atta"]
        XCTAssertTrue(listStock.waitForExistence(timeout: 5)); XCTAssertTrue(listStock.label.contains("No stock"))
        app.tabBars.buttons["Plan"].tap(); app.buttons["Import & export"].tap()
        let confirm = app.buttons["Confirm import"]; reveal(confirm, in: app); confirm.tap()
        XCTAssertFalse(confirm.exists); app.buttons["Done"].tap(); app.tabBars.buttons["Pantry"].tap()
        XCTAssertTrue(listStock.waitForExistence(timeout: 5))
        XCTAssertTrue(listStock.label.contains("≈5,000 g in stock"), "The existing Pantry view must refresh after the real import commit")
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Pantry-active-estimated-after-import"; screenshot.lifetime = .keepAlways; add(screenshot)
        app.staticTexts["Whole wheat atta"].firstMatch.tap()
        let detailStock = app.staticTexts["ingredient-stock-om-atta"]
        XCTAssertTrue(detailStock.waitForExistence(timeout: 5)); XCTAssertEqual(detailStock.label, "≈5,000 g in stock")
        let lot = app.descendants(matching: .any).matching(identifier: "pantry-lot-ui-atta-lot").firstMatch
        reveal(lot, in: app); XCTAssertTrue(lot.exists)
    }
    func testImportPreviewShowsScheduleBeforeExplicitConfirmation() throws {
        continueAfterFailure = false
        let fixtureURL = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "cooking-fixture", withExtension: "json"))
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing"]
        app.launchEnvironment["OPENMEAL_UI_TEST_PREVIEW"] = try String(contentsOf: fixtureURL, encoding: .utf8)
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Plan"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Plan"].tap(); app.buttons["Import & export"].tap()
        let schedule = app.buttons["Meal schedule (1)"]
        reveal(schedule, in: app); schedule.tap()
        XCTAssertTrue(app.staticTexts["Eggs"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Nutrition estimate"].firstMatch.exists, "Every imported meal should expose its scaled estimate, including unknown nutrients")
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Plan-import-preview"; screenshot.lifetime = .keepAlways; add(screenshot)
        let confirm = app.buttons["Confirm import"]
        reveal(confirm, in: app); confirm.tap()
        XCTAssertFalse(app.buttons["Confirm import"].exists)
        app.buttons["Done"].tap(); app.tabBars.buttons["Pantry"].tap()
        XCTAssertTrue(app.staticTexts["Eggs"].firstMatch.waitForExistence(timeout: 5))
    }
    func testActualPreparationAndPartialEatingNeverDeductRawFoodTwice() throws {
        continueAfterFailure = false
        executionTimeAllowance = 240 // Includes the first cold simulator/app launch.
        let fixtureURL = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "cooking-fixture", withExtension: "json"))
        let pantryURL = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "pantry-fixture", withExtension: "json"))
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launchEnvironment["OPENMEAL_UI_TEST_DOCUMENT"] = try String(contentsOf: fixtureURL, encoding: .utf8)
        app.launchEnvironment["OPENMEAL_UI_TEST_PANTRY"] = try String(contentsOf: pantryURL, encoding: .utf8)
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Plan"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Plan"].tap(); app.buttons["Recipes"].tap()
        let recipe = app.staticTexts["Eggs"].firstMatch
        XCTAssertTrue(recipe.waitForExistence(timeout: 5)); recipe.tap()
        reveal(app.buttons["Start cooking"], in: app); app.buttons["Start cooking"].tap()
        let actual = app.textFields["Actual quantity for Eggs"]
        XCTAssertTrue(actual.waitForExistence(timeout: 5)); actual.tap(); actual.typeText(XCUIKeyboardKey.delete.rawValue + "3")
        let portions = app.textFields["Prepared portions"]
        reveal(portions, in: app); portions.tap(); portions.typeText(XCUIKeyboardKey.delete.rawValue + "2")
        app.buttons["Done typing"].firstMatch.tap()
        reveal(app.buttons["Commit preparation"], in: app); app.buttons["Commit preparation"].tap()
        app.buttons["Save preparation"].tap()
        XCTAssertTrue(app.staticTexts["Preparation saved"].waitForExistence(timeout: 5))
        app.buttons["Log consumption / store leftovers"].tap()
        let consumed = app.textFields["Consumed portions"]
        reveal(consumed, in: app); consumed.tap(); consumed.typeText("0.5")
        app.buttons["Done typing"].firstMatch.tap()
        reveal(app.buttons["Log consumed food"], in: app); app.buttons["Log consumed food"].tap()
        app.buttons["Confirm consumption"].tap()
        let remaining = app.descendants(matching: .any).matching(identifier: "batch-remaining-portions").firstMatch
        reveal(remaining, in: app, towardTop: true)
        XCTAssertTrue(remaining.waitForExistence(timeout: 5))
        XCTAssertEqual(remaining.value as? String, "1.5", "Only the half portion eaten is removed from prepared food")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Done"].tap()
        app.tabBars.buttons["Log"].tap()
        XCTAssertTrue(app.staticTexts["Eggs"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Pantry"].tap(); app.staticTexts["Eggs"].firstMatch.tap()
        let balance = app.descendants(matching: .any).matching(identifier: "pantry-lot-ui-eggs-lot").firstMatch
        reveal(balance, in: app)
        XCTAssertEqual(balance.value as? String, "3 count, exact", "Preparation used 3 of 6 eggs; eating did not deduct another 3")
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Raw-stock-after-partial-eating"; screenshot.lifetime = .keepAlways; add(screenshot)
    }
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, towardTop: Bool = false) {
        if app.keyboards.firstMatch.exists {
            guard let done = app.buttons.matching(identifier: "Done typing").allElementsBoundByIndex.first(where: { $0.isHittable }) else { XCTFail("An open numeric keyboard must provide Done typing"); return }
            done.tap()
        }
        for _ in 0..<10 {
            if element.exists && element.isHittable { return }
            let above = element.exists ? (element.frame.height > 0 && element.frame.midY < app.frame.midY) : towardTop
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: above ? 0.4 : 0.65))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: above ? 0.65 : 0.4))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(element.isHittable, "Expected control to be reachable: \(element)")
    }
    func testInvalidIngredientSaveShowsErrorAndPreservesDraft() {
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing"]; app.launch()
        XCTAssertTrue(app.tabBars.buttons["Pantry"].waitForExistence(timeout: 10)); app.tabBars.buttons["Pantry"].tap()
        app.buttons["Add ingredient"].tap()
        let category = app.textFields["Category"]; XCTAssertTrue(category.waitForExistence(timeout: 5))
        category.tap(); category.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (category.value as? String ?? "").count) + "Preserved category")
        app.navigationBars["Ingredient"].buttons["Save"].tap()
        let failure = XCTAttachment(screenshot: app.screenshot()); failure.name = "Ingredient-validation-error"; failure.lifetime = .keepAlways; add(failure)
        print("VALIDATION_HIERARCHY\n" + app.debugDescription)
        let messages = app.staticTexts.matching(identifier: "operation-error-message")
        XCTAssertTrue(messages.firstMatch.waitForExistence(timeout: 5), "The active editor must show a readable error")
        guard let message = messages.allElementsBoundByIndex.first(where: { $0.isHittable }) else { XCTFail("No visible editor error banner"); return }
        XCTAssertTrue(message.isHittable, "The error must be visible above the keyboard")
        XCTAssertTrue(message.label.contains("Name is required"))
        XCTAssertTrue(app.navigationBars["Ingredient"].exists)
        XCTAssertEqual(category.value as? String, "Preserved category")
        let name = app.textFields["Name"]; name.tap(); name.typeText("Recovered ingredient")
        let save = app.navigationBars["Ingredient"].buttons["Save"]
        XCTAssertTrue(save.isHittable, "Validation must not obstruct Save")
        save.tap()
        XCTAssertTrue(app.staticTexts["Recovered ingredient"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["operation-error-message"].exists)
    }
    func testFiveTabsIngredientWaterAndSettings() throws {
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing"]; app.launch()
        XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 10))
        for label in ["Today", "Plan", "Log", "Pantry", "Stats"] { XCTAssertTrue(app.tabBars.buttons[label].exists) }
        app.tabBars.buttons["Pantry"].tap()
        app.buttons["Add ingredient"].tap()
        let name = app.textFields["Name"]; XCTAssertTrue(name.waitForExistence(timeout: 5)); name.tap(); name.typeText("Test carrots")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Test carrots"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Log"].tap(); app.buttons["Water"].tap()
        let water = app.textFields["Water (ml)"]; XCTAssertTrue(water.waitForExistence(timeout: 5)); water.tap(); water.typeText("250"); app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["250 ml"].waitForExistence(timeout: 5))
        app.tabBars.buttons["Today"].tap(); app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Settings"; screenshot.lifetime = .keepAlways; add(screenshot)
    }
    func testLargeTextNavigation() {
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]; app.launch()
        for name in ["Pantry", "Plan", "Stats", "Log", "Today"] { app.tabBars.buttons[name].tap() }
        XCTAssertTrue(app.buttons["Settings"].exists)
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Today-AccessibilityXXXL"; screenshot.lifetime = .keepAlways; add(screenshot)
    }
    func testShoppingReserveEditorAndPackagePreviewWithoutScheduledMeals() {
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing"]; app.launch()
        XCTAssertTrue(app.tabBars.buttons["Pantry"].waitForExistence(timeout: 10)); app.tabBars.buttons["Pantry"].tap()
        app.buttons["Add ingredient"].tap(); app.textFields["Name"].tap(); app.textFields["Name"].typeText("Rice")
        app.navigationBars["Ingredient"].buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Rice"].waitForExistence(timeout: 5)); app.staticTexts["Rice"].tap()
        reveal(app.buttons["Shopping preferences"], in: app); app.buttons["Shopping preferences"].tap()
        let preferenceRow = app.switches["Use shopping preferences"]
        XCTAssertTrue(preferenceRow.waitForExistence(timeout: 5))
        let preferenceSwitch = preferenceRow.switches.firstMatch
        XCTAssertTrue(preferenceSwitch.exists, "Use the native switch control within the labelled row")
        preferenceSwitch.tap()
        XCTAssertEqual(preferenceSwitch.value as? String, "1", "Preferences must be enabled before their fields appear")
        let minimum = app.textFields["Minimum to keep (optional)"]
        reveal(minimum, in: app); minimum.tap(); minimum.typeText("350")
        let package = app.textFields["Package size (optional)"]
        reveal(package, in: app); package.tap(); package.typeText("500")
        let save = app.navigationBars["Shopping preferences"].buttons["Save"]
        reveal(save, in: app); save.tap()
        XCTAssertTrue(app.navigationBars["Rice"].waitForExistence(timeout: 5))
        app.navigationBars["Rice"].buttons.element(boundBy: 0).tap()
        app.buttons["Shopping"].tap(); app.buttons["Review next 7 days' shortages"].tap()
        XCTAssertTrue(app.staticTexts["Suggested purchase: 500 g"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Need 350 · available 0 · shortage 350 g"].exists)
        reveal(app.buttons["Replace reviewed items"], in: app); app.buttons["Replace reviewed items"].tap()
        XCTAssertTrue(app.staticTexts["500 g"].waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot()); screenshot.name = "Shopping-package-suggestion"; screenshot.lifetime = .keepAlways; add(screenshot)
    }
}
