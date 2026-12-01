import XCTest

@MainActor final class ReconciliationFlowTests: XCTestCase {
    func testPreviewDoesNotCorrectStockUntilConfirmationAndRetryIsNoOp() throws {
        continueAfterFailure=false
        let url=try XCTUnwrap(Bundle(for: Self.self).url(forResource: "preparation-history-state", withExtension: "json"))
        let backup=try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let payload=try XCTUnwrap(backup["payload"] as? [String: Any])
        var state=try XCTUnwrap(payload["state"] as? [String: Any])
        let ingredient: [String: Any]=["id":"bread","name":"Synthetic bread","aliases":[],"category":"Bread","defaultUnit":"count","nutrition":[:],"referenceQuantity":100,"referenceUnit":"g","basis":"asSold","conversions":[:],"archived":false]
        state["ingredients"]=[ingredient]
        state["lots"]=[["id":"bread-lot","ingredientID":"bread","remainingQuantity":400,"unit":"count","confidence":"exact","currency":"INR","storage":"Pantry","isOpened":false,"status":"available"]]
        var corrected=ingredient; corrected["defaultUnit"]="g"
        let request: [String: Any]=["formatVersion":1,"id":"synthetic-reconciliation-ui","expectedStates":[state],"ingredientCorrections":[corrected],"lotCorrections":[["lotID":"bread-lot","originalQuantity":400,"remainingQuantity":400,"unit":"g","confidence":"exact","reason":"User confirmed grams"]],"preparations":[],"physicalTaskIDs":[],"lotTransfers":[],"wastes":[]]
        let app=XCUIApplication(); app.launchArguments=["--ui-testing","-AppleLanguages","(en)","-AppleLocale","en_US"]
        app.launchEnvironment["OPENMEAL_UI_TEST_STATE"]=String(decoding: try JSONSerialization.data(withJSONObject: state), as: UTF8.self)
        app.launchEnvironment["OPENMEAL_UI_TEST_RECONCILIATION"]=String(decoding: try JSONSerialization.data(withJSONObject: request), as: UTF8.self)
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Pantry"].waitForExistence(timeout:10)); app.tabBars.buttons["Pantry"].tap()
        let stock=app.staticTexts["pantry-stock-bread"]
        XCTAssertTrue(stock.waitForExistence(timeout:5)); XCTAssertTrue(stock.label.contains("400 count in stock"))
        openReconciliation(in:app)
        let confirm=app.buttons["confirmReconciliation"]; reveal(confirm,in:app)
        XCTAssertTrue(confirm.exists); XCTAssertFalse(app.staticTexts["reconciliationSaved"].exists)
        app.navigationBars.buttons.element(boundBy:0).tap()
        app.buttons["Done"].tap(); app.tabBars.buttons["Pantry"].tap()
        XCTAssertTrue(stock.label.contains("400 count in stock"),"Opening and leaving preview must not correct stock")
        openReconciliation(in:app); reveal(confirm,in:app); confirm.tap()
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"reconciliationSaved").firstMatch.waitForExistence(timeout:5))
        app.navigationBars.buttons.element(boundBy:0).tap()
        let link=app.buttons["Reconcile exported data"]; reveal(link,in:app); link.tap()
        let duplicate=app.staticTexts["Already applied. Confirmation changes nothing."]
        reveal(duplicate,in:app); XCTAssertTrue(duplicate.exists)
        reveal(confirm,in:app); confirm.tap()
        app.navigationBars.buttons.element(boundBy:0).tap(); app.buttons["Done"].tap(); app.tabBars.buttons["Pantry"].tap()
        XCTAssertTrue(stock.waitForExistence(timeout:5)); XCTAssertEqual(stock.label,"Bread · 400 g in stock")
        let screenshot=XCTAttachment(screenshot:app.screenshot()); screenshot.name="Reconciled-bread-grams-after-explicit-confirmation"; screenshot.lifetime = .keepAlways; add(screenshot)
    }
    private func openReconciliation(in app: XCUIApplication) {
        app.tabBars.buttons["Plan"].tap(); app.buttons["Import & export"].tap()
        let link=app.buttons["Reconcile exported data"]; reveal(link,in:app); link.tap()
    }
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<10 { if element.exists && element.isHittable { return }; app.swipeUp() }
        XCTAssertTrue(element.exists)
    }
}
