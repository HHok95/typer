import XCTest

/// The system keyboard in the Companion app's try field, light and dark, idle and after "kda".
/// Appearance is set with `simctl ui` before launch. XCUIDevice.appearance alone left the framebuffer light.
final class SystemKeyboardShotTests: XCTestCase {
    func testSystemKeyboardLight() { capture(dark: false) }
    func testSystemKeyboardDark() { capture(dark: true) }

    private func capture(dark: Bool) {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        let app = XCUIApplication()
        app.launchArguments = ["-onboarded"]
        app.launch()
        // The workflow sets `simctl ui appearance` and keeps setting it. Give that a moment to land.
        Thread.sleep(forTimeInterval: 1)
        let name = dark ? "dark" : "light"
        let field = findField(app)
        field.tap()
        let keyboard = app.keyboards.firstMatch
        if !keyboard.waitForExistence(timeout: 8) {
            let missing = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            missing.name = "system-\(name)-missing"
            missing.lifetime = .keepAlways
            add(missing)
            XCTFail("system keyboard did not appear")
        }
        attach(keyboard, "system-\(name)-element-rest")
        attachScreen("system-\(name)-rest")
        field.typeText("kda")
        let typed = field.value as? String ?? ""
        XCTAssertTrue(typed.contains("kda"), "field value was \(typed)")
        attach(keyboard, "system-\(name)-element-kda")
        attachScreen("system-\(name)-kda")
        app.terminate()
    }

    /// The keyboard element's own screenshot is a flat stand-in. The screen framebuffer is the stock keyboard.
    private func attachScreen(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func findField(_ app: XCUIApplication) -> XCUIElement {
        let views = app.textViews["try-field"]
        let fields = app.textFields["try-field"]
        for _ in 0..<6 {
            if views.exists && views.isHittable { return views }
            if fields.exists && fields.isHittable { return fields }
            app.swipeUp()
        }
        let found = views.exists ? views : fields
        XCTAssertTrue(found.waitForExistence(timeout: 4), "try field not on screen")
        return found
    }

    private func attach(_ element: XCUIElement, _ name: String) {
        let shot = XCTAttachment(screenshot: element.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
