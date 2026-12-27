import XCTest

/// Taps through what a homeowner does, on the real forecast: watch a ZIP code, turn the reminder on, follow the burst steps, save the shutoff.
final class WalkTests: XCTestCase {
    private func open(_ arguments: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }
    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    // The weather service can take several attempts. A warning can also push
    // the reminder off screen. Record the actual screen if the read fails.
    private func liveForecast(_ app: XCUIApplication, zip: String) {
        let source = app.descendants(matching: .any)["forecast-" + zip].firstMatch
        let retry = app.buttons["Try again"]
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            source.exists || retry.exists
        }, object: app)
        let result = XCTWaiter.wait(for: [loaded], timeout: 110)
        if retry.exists {
            keep("forecast-error-" + zip)
            retry.tap()
        }
        if !source.waitForExistence(timeout: 110) {
            keep("forecast-missing-" + zip)
            XCTFail("No current forecast for " + zip + ". First attempt: " + String(describing: result))
        }
    }

    private func reminder(_ app: XCUIApplication) -> XCUIElement {
        let toggle = app.switches["Remind me at 5 PM"]
        for _ in 0..<3 where !toggle.isHittable { app.swipeUp() }
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        return toggle
    }

    func test1WatchAZipCode() {
        let app = open()
        let zip = app.textFields["ZIP code"]
        XCTAssertTrue(zip.waitForExistence(timeout: 30))
        keep("10-start")
        zip.tap()
        zip.typeText("00000")
        app.buttons["Show my nights"].tap()
        XCTAssertTrue(app.staticTexts["We have no US ZIP code area by that number. A nearby one works too."].waitForExistence(timeout: 10))
        keep("11-unknown-zip")
        zip.tap()
        zip.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "55401")
        app.buttons["Show my nights"].tap()
        XCTAssertTrue(app.navigationBars["Minneapolis"].waitForExistence(timeout: 20))
        liveForecast(app, zip: "55401")
        keep("12-live-forecast")
        let remind = reminder(app)
        remind.switches.firstMatch.exists ? remind.switches.firstMatch.tap() : remind.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 10) { allow.tap() }
        sleep(2)
        XCTAssertEqual(reminder(app).value as? String, "1")
        app.swipeUp()
        keep("13-checklist-and-nights")
        app.swipeUp()
        keep("14-nights")
        // The ZIP code, its forecast and the reminder are still there after the app is closed.
        app.terminate()
        app.launch()
        XCTAssertTrue(app.navigationBars["Minneapolis"].waitForExistence(timeout: 20))
        XCTAssertEqual(reminder(app).value as? String, "1")
        app.buttons["Change ZIP code"].firstMatch.tap()
        let again = app.textFields["ZIP code"]
        XCTAssertTrue(again.waitForExistence(timeout: 10))
        again.tap()
        again.typeText("33139")
        app.buttons["Show my nights"].tap()
        XCTAssertTrue(app.navigationBars["Miami Beach"].waitForExistence(timeout: 20))
        // Check the forecast for the new ZIP independently of the weather there.
        liveForecast(app, zip: "33139")
        XCTAssertFalse(app.descendants(matching: .any)["forecast-55401"].firstMatch.exists)
        keep("15-miami")
    }

    func test2BurstStepsAndHelp() {
        let app = open(["-demo", "-tab", "burst"])
        XCTAssertTrue(app.navigationBars["Pipe burst"].waitForExistence(timeout: 30))
        app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Shut off the main water valve'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Start over"].waitForExistence(timeout: 10))
        keep("20-burst")
        app.buttons["It is frozen"].firstMatch.tap()
        keep("21-frozen")
        let help = app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Repair help and costs for 55401'")).firstMatch
        for _ in 0..<5 where !help.isHittable { app.swipeUp() }
        keep("22-help")
        help.tap()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 30))
        sleep(12)
        keep("23-safari")
    }

    func test3SaveTheShutoff() {
        let app = open(["-tab", "home"])
        XCTAssertTrue(app.navigationBars["My home"].waitForExistence(timeout: 30))
        keep("30-home-empty")
        let note = app.descendants(matching: .any)["note-water"].firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 10))
        note.tap()
        note.typeText("Basement, behind the furnace")
        keep("31-home-typed")
        app.terminate()
        app.launchArguments = ["-tab", "burst"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Basement, behind the furnace"].waitForExistence(timeout: 20))
        keep("32-shutoff-on-burst")
    }

    func test4CostsAndAbout() {
        let app = open(["-demo", "-tab", "costs"])
        XCTAssertTrue(app.navigationBars["Costs and claims"].waitForExistence(timeout: 30))
        keep("40-costs")
        for _ in 0..<3 { app.swipeUp() }
        keep("41-deadlines")
        app.tabBars.buttons["Freeze"].tap()
        app.buttons["About this app"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 10))
        keep("42-about")
        app.swipeUp()
        keep("43-about-end")
    }

    func test5Spanish() {
        let app = open(["-demo", "-AppleLanguages", "(es)", "-AppleLocale", "es_US"])
        XCTAssertTrue(app.tabBars.buttons["Helada"].waitForExistence(timeout: 60))
        sleep(2)
        keep("50-es-freeze")
        app.swipeUp()
        keep("51-es-freeze-2")
        app.tabBars.buttons.element(boundBy: 1).tap()
        sleep(1)
        keep("52-es-burst")
        app.swipeUp()
        keep("53-es-burst-2")
        app.tabBars.buttons.element(boundBy: 2).tap()
        sleep(1)
        keep("54-es-home")
        app.tabBars.buttons.element(boundBy: 3).tap()
        sleep(1)
        keep("55-es-costs")
        for _ in 0..<3 { app.swipeUp() }
        keep("56-es-deadlines")
    }
}
