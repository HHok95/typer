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

        guard ensureKhmerSwiftEnabled() else { return }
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
    /// iOS 27 names those rows by identifier. Older systems still use the visible label.
    private func ensureKhmerSwiftEnabled() -> Bool {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        shot("settings")
        guard open(settings, ids: ["com.apple.settings.general"], label: "General") else { return false }
        // The Keyboard row is on this page. Wait until About is gone, or the next swipe stays on General.
        guard open(settings, ids: ["com.apple.settings.general.keyboard"], label: "Keyboard", untilGone: "com.apple.settings.general.about") else { return false }
        guard open(settings, ids: ["KEYBOARDS", "com.apple.settings.keyboard.keyboards"], label: "Keyboards") else { return false }
        shot("keyboard-list")
        if listed(settings, "KhmerSwift") {
            shot("keyboard-enabled")
            return true
        }
        guard open(settings, ids: ["AddNewKeyboard"], label: "Add New Keyboard", prefix: "Add New Keyboard") else { return false }
        if !listed(settings, "KhmerSwift") {
            let search = settings.searchFields.firstMatch
            if !search.exists, settings.buttons["Search"].firstMatch.waitForExistence(timeout: 2) {
                settings.buttons["Search"].firstMatch.tap()
            }
            if search.waitForExistence(timeout: 3) {
                search.tap()
                search.typeText("Khmer")
            }
        }
        guard open(settings, ids: [], label: "KhmerSwift", prefix: "KhmerSwift") else { return false }
        let allow = springboard.buttons["Allow"]
        let allowInSettings = settings.buttons["Allow"]
        if allow.waitForExistence(timeout: 3) || allowInSettings.waitForExistence(timeout: 1) {
            shot("full-access-prompt")
            (allow.exists ? allow : allowInSettings).tap()
        }
        if !listed(settings, "KhmerSwift") {
            let back = settings.navigationBars.buttons.element(boundBy: 0)
            if back.waitForExistence(timeout: 2) { back.tap() }
        }
        let enabled = waitUntil(timeout: 8) { self.listed(settings, "KhmerSwift") }
        XCTAssertTrue(enabled, "KhmerSwift was not in the keyboard list. \(self.visible(settings))")
        if enabled { shot("keyboard-enabled") }
        return enabled
    }

    private func listed(_ app: XCUIApplication, _ name: String) -> Bool {
        let pred = NSPredicate(format: "label BEGINSWITH %@ OR identifier BEGINSWITH %@", name, name)
        return app.staticTexts.matching(pred).firstMatch.exists
            || app.buttons.matching(pred).firstMatch.exists
            || app.cells.matching(pred).firstMatch.exists
    }

    private func switchToKhmerSwift(_ app: XCUIApplication) {
        if khmerSwiftIsActive(app) { return }
        // iOS 27 exposes keyboard keys as Key. A Button query resolves the same control and then refuses the press.
        let globe = keyboardKey(app, labels: ["Next keyboard", "Globe"])
        XCTAssertTrue(globe.waitForExistence(timeout: 8), "the globe was not on the keyboard. \(keyboardLabels(app))")
        guard globe.exists else { return }
        globe.press(forDuration: 1.2)
        let choice = NSPredicate(format: "label CONTAINS 'KhmerSwift'")
        let menu = app.buttons.matching(choice).firstMatch
        let menuCell = app.cells.matching(choice).firstMatch
        if menu.waitForExistence(timeout: 4), menu.isHittable {
            menu.tap()
        } else if menuCell.waitForExistence(timeout: 2) {
            activate(menuCell)
        } else {
            for _ in 0..<4 {
                if khmerSwiftIsActive(app) { return }
                tap(globe)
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
        let key = keyboardKey(app, labels: ["delete"])
        XCTAssertTrue(key.waitForExistence(timeout: 8), "delete was not on the keyboard. \(keyboardLabels(app))")
        guard key.exists else { return }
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

    /// iOS 27 rows are buttons with identifiers. A static text with the same name does not navigate.
    /// `untilGone` is a control that exists only on the page being left, so the next swipe cannot start early.
    @discardableResult
    private func open(_ app: XCUIApplication, ids: [String], label: String, prefix: String? = nil, untilGone: String? = nil) -> Bool {
        let describe = ids.first ?? prefix ?? label
        for _ in 0..<3 {
            var tapped = false
            for _ in 0..<8 {
                if let element = match(app, ids: ids, label: label, prefix: prefix) {
                    tap(element)
                    tapped = true
                    break
                }
                app.swipeUp()
            }
            if !tapped {
                XCTFail("could not find \(describe). \(visible(app))")
                return false
            }
            guard let untilGone else { return true }
            if waitUntil(timeout: 5, { !app.buttons[untilGone].exists }) { return true }
        }
        XCTFail("\(label) did not open. \(visible(app))")
        return false
    }

    private func match(_ app: XCUIApplication, ids: [String], label: String, prefix: String?) -> XCUIElement? {
        var pool: [XCUIElement] = []
        for id in ids {
            pool.append(app.buttons[id])
            pool.append(app.cells[id])
        }
        pool.append(app.buttons[label])
        pool.append(app.cells[label])
        if let prefix {
            let pred = NSPredicate(format: "label BEGINSWITH %@ OR identifier BEGINSWITH %@", prefix, prefix)
            pool.append(app.buttons.matching(pred).firstMatch)
            pool.append(app.cells.matching(pred).firstMatch)
        }
        return pool.first(where: { $0.exists && $0.isHittable })
    }

    private func activate(_ element: XCUIElement) {
        if element.elementType == .cell {
            let inner = element.buttons.firstMatch
            if inner.exists && inner.isHittable {
                inner.tap()
                return
            }
        }
        element.tap()
    }

    /// iOS 27 reports a software key as Key. Querying it as a button makes the press fail.
    private func keyboardKey(_ app: XCUIApplication, labels: [String]) -> XCUIElement {
        let pred = NSPredicate(format: "label IN %@", labels as NSArray)
        let key = app.keyboards.keys.matching(pred).firstMatch
        if key.waitForExistence(timeout: 3) { return key }
        return app.keyboards.descendants(matching: .any).matching(pred).firstMatch
    }

    private func tapLabel(_ app: XCUIApplication, _ label: String, or other: String? = nil) {
        let labels = [label, other].compactMap { $0 }
        let element = keyboardKey(app, labels: labels)
        XCTAssertTrue(element.waitForExistence(timeout: 8), "no key \(labels.joined(separator: " or ")). \(keyboardLabels(app))")
        guard element.exists else { return }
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
        query.allElementsBoundByIndex.prefix(24).map { element in
            let label = element.label
            let id = element.identifier
            if label.isEmpty { return id.isEmpty ? "(blank)" : id }
            return id.isEmpty ? label : "\(label) [\(id)]"
        }
    }

    private func visible(_ app: XCUIApplication) -> String {
        "Texts: \(names(app.staticTexts)) Buttons: \(names(app.buttons))"
    }

    private func keyboardLabels(_ app: XCUIApplication) -> String {
        "Keys: \(names(app.keyboards.keys)) Buttons: \(names(app.keyboards.buttons))"
    }

    private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(appearance)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
