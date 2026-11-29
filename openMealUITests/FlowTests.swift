import XCTest

@MainActor final class FlowTests: XCTestCase {
    func testInvalidIngredientSaveShowsErrorAndPreservesDraft() {
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing"]; app.launch()
        XCTAssertTrue(app.tabBars.buttons["Pantry"].waitForExistence(timeout: 10)); app.tabBars.buttons["Pantry"].tap()
        app.buttons["Add ingredient"].tap()
        let category = app.textFields["Category"]; XCTAssertTrue(category.waitForExistence(timeout: 5))
        category.tap(); category.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: (category.value as? String ?? "").count) + "Preserved category")
        app.navigationBars["Ingredient"].buttons["Save"].tap()
        let failure = XCTAttachment(screenshot: app.screenshot()); failure.name = "Ingredient-validation-error"; failure.lifetime = .keepAlways; add(failure)
        print("VALIDATION_HIERARCHY\n" + app.debugDescription)
        let message = app.staticTexts.matching(identifier: "operation-error-message").matching(NSPredicate(format: "hittable == true")).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5), "The active editor must show a readable error")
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
}
