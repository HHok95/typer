import XCTest

/// Types a Sing phrase on the KhmerSwift keyboard, opens the candidate list, picks row 2, then deletes it.
///
/// The test runs in the Companion app. It cannot see the keyboard extension's process, so it drives the
/// keys and the suggestion controls through the labels the keyboard publishes, and it reads the result
/// from the try field. Light and dark come from the KhmerSwift test plan (`APPEARANCE`).
final class KeyboardFlowTests: XCTestCase {
    private var appearance = "light"

    func testTypesAPhrasePicksTheSecondSuggestionAndDeletes() {
        appearance = ProcessInfo.processInfo.environment["APPEARANCE"] == "dark" ? "dark" : "light"
        XCUIDevice.shared.appearance = appearance == "dark" ? .dark : .light

        let app = XCUIApplication()
        app.launchArguments = ["-onboarded"]
        app.launch()
        shot("launched")

        ensureKhmerSwiftEnabled()
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        let field = findField(app)
        field.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 15), "the keyboard did not appear")
        switchToKhmerSwift(app)
        shot("khmer-keyboard")

        typePhrase(app)
        let shown = waitForKhmerSuggestion(app)
        shot("suggestions")
        XCTAssertFalse(shown.isEmpty, "the suggestion bar did not show Khmer")

        let count = identified(app, "suggestion-count")
        XCTAssertTrue(count.waitForExistence(timeout: 8), "the suggestion count was not on the bar")
        tap(count)
        let row = identified(app, "suggestion-row-2")
        XCTAssertTrue(row.waitForExistence(timeout: 8), "row 2 did not open")
        shot("suggestion-list")
        let word = candidate(in: row.label)
        XCTAssertFalse(word.isEmpty, "row 2 had no candidate in \(row.label)")
        tap(row)

        let picked = waitUntil(timeout: 8) { self.fieldText(field).contains(word) }
        shot("picked")
        XCTAssertTrue(picked, "the field was \(fieldText(field)), row 2 was \(word)")

        delete(word, from: field, in: app)
        shot("deleted")
        XCTAssertFalse(fieldText(field).contains(word), "the field still had \(word): \(fieldText(field))")
    }

    // MARK: keyboard setup

    /// Settings, General, Keyboard, Keyboards. Add KhmerSwift when it is not already in the list.
    private func ensureKhmerSwiftEnabled() {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        shot("settings")
        open(settings, anyOf: ["General"])
        open(settings, anyOf: ["Keyboard"])
        open(settings, anyOf: ["Keyboards"])
        shot("keyboard-list")
        if listed(settings, "KhmerSwift") {
            shot("keyboard-enabled")
            return
        }
        open(settings, beginsWith: "Add New Keyboard")
        open(settings, beginsWith: "KhmerSwift")
        let allow = springboard.buttons["Allow"]
        let allowInSettings = settings.buttons["Allow"]
        if allow.waitForExistence(timeout: 3) || allowInSettings.waitForExistence(timeout: 1) {
            shot("full-access-prompt")
            (allow.exists ? allow : allowInSettings).tap()
        }
        if !listed(settings, "KhmerSwift") {
            // Some iOS versions stay on the add screen until the name is chosen a second time.
            _ = settings.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 2)
            if settings.navigationBars.buttons.element(boundBy: 0).exists {
                settings.navigationBars.buttons.element(boundBy: 0).tap()
            }
        }
        XCTAssertTrue(waitUntil(timeout: 8) { self.listed(settings, "KhmerSwift") },
                      "KhmerSwift was not in the keyboard list. Cells: \(names(settings.cells))")
        shot("keyboard-enabled")
    }

    private func listed(_ app: XCUIApplication, _ name: String) -> Bool {
        let pred = NSPredicate(format: "label BEGINSWITH %@", name)
        return app.cells.matching(pred).firstMatch.exists || app.buttons.matching(pred).firstMatch.exists
    }

    private func switchToKhmerSwift(_ app: XCUIApplication) {
        if khmerSwiftIsActive(app) { return }
        let globe = app.keyboards.buttons.matching(NSPredicate(format: "label == 'Next keyboard'")).firstMatch
        XCTAssertTrue(globe.waitForExistence(timeout: 8), "the globe was not on the keyboard. Buttons: \(names(app.keyboards.buttons))")
        globe.press(forDuration: 1.2)
        let menu = app.buttons.matching(NSPredicate(format: "label CONTAINS 'KhmerSwift'")).firstMatch
        let menuCell = app.cells.matching(NSPredicate(format: "label CONTAINS 'KhmerSwift'")).firstMatch
        if menu.waitForExistence(timeout: 4) {
            menu.tap()
        } else if menuCell.waitForExistence(timeout: 2) {
            menuCell.tap()
        } else {
            for _ in 0..<4 {
                if khmerSwiftIsActive(app) { return }
                globe.tap()
                _ = khmerSwiftIsActive(app, wait: 2)
            }
        }
        XCTAssertTrue(khmerSwiftIsActive(app, wait: 8), "KhmerSwift did not become the keyboard")
    }

    private func khmerSwiftIsActive(_ app: XCUIApplication, wait: TimeInterval = 0) -> Bool {
        let mark = identified(app, "keyboard-english")
        if wait > 0 { return mark.waitForExistence(timeout: wait) }
        return mark.exists
    }

    // MARK: typing

    private func typePhrase(_ app: XCUIApplication) {
        // An empty field is shifted. One tap of shift turns that off, so the phrase is the lowercase Sing the engine knows.
        tapLabel(app, "shift")
        for letter in ["k", "n", "h", "o", "m"] { tapLabel(app, letter) }
        tapLabel(app, "ដកឃ្លា", or: "space")
        for letter in ["t", "o", "v"] { tapLabel(app, letter) }
    }

    /// The centre slot is the top candidate.
    private func waitForKhmerSuggestion(_ app: XCUIApplication) -> String {
        let slot = identified(app, "suggestion-slot-1")
        let ok = slot.waitForExistence(timeout: 10) && waitUntil(timeout: 8) { self.containsKhmer(slot.label) }
        return ok ? slot.label : ""
    }

    private func candidate(in label: String) -> String {
        guard let comma = label.firstIndex(of: ",") else { return "" }
        return label[label.index(after: comma)...].trimmingCharacters(in: .whitespaces)
    }

    private func delete(_ word: String, from field: XCUIElement, in app: XCUIApplication) {
        let key = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'delete'")).firstMatch
        XCTAssertTrue(key.waitForExistence(timeout: 8), "delete was not on the keyboard")
        for _ in 0..<40 {
            if !fieldText(field).contains(word) { return }
            let before = fieldText(field)
            tap(key)
            _ = waitUntil(timeout: 2) { self.fieldText(field) != before }
        }
    }

    // MARK: finding controls

    private func findField(_ app: XCUIApplication) -> XCUIElement {
        let views = app.textViews["try-field"]
        let fields = app.textFields["try-field"]
        for _ in 0..<8 {
            if views.exists && views.isHittable { return views }
            if fields.exists && fields.isHittable { return fields }
            app.swipeUp()
        }
        let found = views.exists ? views : fields
        XCTAssertTrue(found.waitForExistence(timeout: 6), "the try field was not on screen")
        return found
    }

    @discardableResult
    private func open(_ app: XCUIApplication, anyOf labels: [String]) -> Bool {
        let names = labels as NSArray
        return revealAndTap(
            app.cells.matching(NSPredicate(format: "label IN %@", names)),
            or: app.buttons.matching(NSPredicate(format: "label IN %@", names)),
            in: app,
            describe: labels.joined(separator: " or ")
        )
    }

    @discardableResult
    private func open(_ app: XCUIApplication, beginsWith prefix: String) -> Bool {
        revealAndTap(
            app.cells.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)),
            or: app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)),
            in: app,
            describe: prefix
        )
    }

    /// Cells and buttons are separate queries. `XCUIElementQuery` has no `union` in the iOS 27 SDK.
    private func revealAndTap(_ cells: XCUIElementQuery, or buttons: XCUIElementQuery, in app: XCUIApplication, describe: String) -> Bool {
        for _ in 0..<8 {
            let cell = cells.firstMatch
            if cell.exists { cell.tap(); return true }
            let button = buttons.firstMatch
            if button.exists { button.tap(); return true }
            app.swipeUp()
        }
        XCTFail("could not find \(describe). Cells: \(names(app.cells))")
        return false
    }

    private func tapLabel(_ app: XCUIApplication, _ label: String, or other: String? = nil) {
        let labels = [label, other].compactMap { $0 }
        let element = app.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", labels)).firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 8), "no key \(labels.joined(separator: " or ")). Labels: \(names(app.keyboards.buttons))")
        tap(element)
    }

    private func tap(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    private func identified(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@", identifier)).firstMatch
    }

    private func fieldText(_ field: XCUIElement) -> String {
        field.value as? String ?? ""
    }

    private func containsKhmer(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x1780...0x17FF).contains($0.value) }
    }

    private func waitUntil(timeout: TimeInterval, _ check: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if check() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return check()
    }

    private func names(_ query: XCUIElementQuery) -> [String] {
        query.allElementsBoundByIndex.prefix(24).map(\.label)
    }

    private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(appearance)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
