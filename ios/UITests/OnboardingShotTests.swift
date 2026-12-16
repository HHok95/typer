import XCTest

/// Each onboarding screen, in the appearance the test plan sets (`APPEARANCE`).
/// The tour pages draw KeyboardView, so these shots are the keyboard the app ships.
final class OnboardingShotTests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testOnboardingScreens() {
        let appearance = ProcessInfo.processInfo.environment["APPEARANCE"] == "dark" ? "dark" : "light"
        XCUIDevice.shared.appearance = appearance == "dark" ? .dark : .light

        let app = XCUIApplication()
        app.launchArguments = ["-show-onboarding"]
        app.launch()

        let pages = ["welcome", "type", "suggestions", "layout", "english", "setup", "try"]
        for (index, name) in pages.enumerated() {
            if index > 0 { left(app, "onboarding-\(pages[index - 1])") }
            onScreen(app, "onboarding-\(name)")
            check(name, in: app)
            shot("onboarding-\(appearance)-\(name)")
            if index < pages.count - 1 { advance(app) }
        }
    }

    /// The previous page has left the screen. TabView can keep it in the tree.
    private func left(_ app: XCUIApplication, _ identifier: String) {
        let query = app.descendants(matching: .any).matching(identifier: identifier)
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            var hit = false
            for i in 0..<query.count where query.element(boundBy: i).exists && query.element(boundBy: i).isHittable {
                hit = true
            }
            if !hit { return }
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTFail("\(identifier) was still on screen")
    }

    /// The keyboard sits under a view that does not take hits, so these elements exist without being hittable.
    private func check(_ name: String, in app: XCUIApplication) {
        switch name {
        case "type":
            XCTAssertTrue(exists(app, "suggestion-count"), "the typing bar had no count chip")
            XCTAssertTrue(exists(app, "suggestion-quoted"), "the typing bar had no quoted text")
            XCTAssertTrue(exists(app, "suggestion-slot-1"), "the typing bar had no top candidate")
            XCTAssertTrue(exists(app, "suggestion-slot-2"), "the typing bar had no second candidate")
        case "suggestions":
            XCTAssertTrue(exists(app, "suggestion-count"), "the open list had no count chip")
            XCTAssertTrue(exists(app, "suggestion-row-1"), "the open list had no first row")
            XCTAssertTrue(exists(app, "suggestion-row-2"), "the open list had no second row")
        case "layout", "english":
            for label in ["English", "Khmer letters", "Clipboard"] {
                let el = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
                XCTAssertTrue(el.waitForExistence(timeout: 8), "the idle bar had no \(label)")
            }
            let hint = app.staticTexts.matching(NSPredicate(
                format: "label == %@ OR label == %@", "ចុច EN ដើម្បីវាយអង់គ្លេស", "Tap EN to type English")).firstMatch
            XCTAssertTrue(hint.waitForExistence(timeout: 8), "the idle bar had no hint")
        default:
            break
        }
    }

    /// A page title is on screen when it can take a hit. A page that is not selected is in the tree but not hittable.
    private func onScreen(_ app: XCUIApplication, _ identifier: String) {
        let query = app.descendants(matching: .any).matching(identifier: identifier)
        let deadline = Date().addingTimeInterval(12)
        while Date() < deadline {
            for i in 0..<query.count {
                let el = query.element(boundBy: i)
                if el.exists && el.isHittable { return }
            }
            Thread.sleep(forTimeInterval: 0.25)
        }
        XCTFail("\(identifier) was not on screen")
    }

    private func exists(_ app: XCUIApplication, _ identifier: String) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.waitForExistence(timeout: 12)
    }

    private func advance(_ app: XCUIApplication) {
        let next = app.descendants(matching: .any)["onboarding-next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), "Next was not on screen")
        next.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.4)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
