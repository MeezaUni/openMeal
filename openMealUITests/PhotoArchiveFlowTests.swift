import XCTest

@MainActor final class PhotoArchiveFlowTests: XCTestCase {
    func testPhotoToolsAreSeparateFromDatabaseReplacement() throws {
        continueAfterFailure=false
        let app=XCUIApplication();app.launchArguments=["--ui-testing","-AppleLanguages","(en)","-AppleLocale","en_US"];app.launch()
        XCTAssertTrue(app.tabBars.buttons["Plan"].waitForExistence(timeout:10))
        app.tabBars.buttons["Plan"].tap();app.buttons["Import & export"].tap()
        let export=app.buttons["save-photo-archive"]
        reveal(export,in:app);XCTAssertTrue(export.exists)
        XCTAssertTrue(app.buttons["preview-photo-archive"].exists)
        XCTAssertFalse(app.buttons["Import photos and mappings"].exists,"Opening export tools must not commit a photo import")
        XCTAssertFalse(app.buttons["Restore and replace current database"].exists,"Replacement requires a separately validated backup preview")
        let screenshot=XCTAttachment(screenshot:app.screenshot());screenshot.name="Private-photo-tools-before-import";screenshot.lifetime = .keepAlways;add(screenshot)
    }
    private func reveal(_ element:XCUIElement,in app:XCUIApplication) {
        for _ in 0..<10 { if element.exists && element.isHittable { return };app.swipeUp() }
        XCTAssertTrue(element.exists)
    }
}
