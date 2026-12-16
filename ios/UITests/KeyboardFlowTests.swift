import XCTest

/// Types a Sing phrase, opens the candidate list, picks row 2, then deletes it.
///
/// The app is launched with `-embed-keyboard`, so the keyboard is drawn under the try field in the
/// companion process. The test does not open Settings and does not switch keyboards. It drives the
/// keys through the labels the keyboard publishes, and it reads the result from the try field.
/// Light and dark come from the KhmerSwift test plan (`APPEARANCE`).
final class KeyboardFlowTests: XCTestCase {
    private var appearance = "light"

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testTypesAPhrasePicksTheSecondSuggestionAndDeletes() {
        appearance = ProcessInfo.processInfo.environment["APPEARANCE"] == "dark" ? "dark" : "light"
        XCUIDevice.shared.appearance = appearance == "dark" ? .dark : .light

        let app = XCUIApplication()
        app.launchArguments = ["-onboarded", "-embed-keyboard"]
        app.launch()
        shot("launched")

        let field = findField(app)
        field.tap()
        revealKeyboard(app)
        shot("khmer-keyboard")

        typePhrase(app)
        let shown = waitForKhmerSuggestion(app)
        shot("suggestions")
        let khmer = CharacterSet(charactersIn: "\u{1780}"..."\u{17FF}")
        XCTAssertTrue(shown.unicodeScalars.contains { khmer.contains($0) },
                      "suggestion slot was \(shown.debugDescription), field was \(fieldText(field).debugDescription)")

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

    /// The keyboard is on the page under the try field. Scroll until our shift key is on screen.
    /// The system keyboard also has a key labeled shift, so this matches key-shift only.
    private func revealKeyboard(_ app: XCUIApplication) {
        let shift = identified(app, "key-shift")
        for _ in 0..<6 {
            if onScreen(shift, in: app) { return }
            app.swipeUp()
        }
        let seen = app.descendants(matching: .any).allElementsBoundByIndex.prefix(40).map(\.label).filter { !$0.isEmpty }
        let ids = app.descendants(matching: .any).allElementsBoundByIndex.prefix(80).map(\.identifier).filter {
            $0.contains("key-") || $0.contains("suggestion") || $0 == "hosted-keyboard" || $0 == "try-field"
        }
        let system = app.keyboards.firstMatch.exists
        XCTAssertTrue(shift.waitForExistence(timeout: 5),
                      "key-shift was not on screen. system keyboard \(system). hosted \(identified(app, "hosted-keyboard").exists). ids: \(ids.joined(separator: " | ")). visible: \(seen.joined(separator: " | "))")
    }

    /// The page keys pass hits through, so `isHittable` stays false. On screen is enough: the tap uses the centre.
    private func onScreen(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame
        guard frame.width > 1, frame.height > 1 else { return false }
        return app.frame.contains(CGPoint(x: frame.midX, y: frame.midY))
    }

    /// A fresh field starts shifted. One shift tap turns that off, then the letters of "knhom tov".
    private func typePhrase(_ app: XCUIApplication) {
        tap(keyboardKey(app, "key-shift"))
        for letter in ["k", "n", "h", "o", "m", "space", "t", "o", "v"] {
            tap(keyboardKey(app, "key-\(letter)"))
        }
    }

    /// The centre slot is the top candidate. Wait until it contains a Khmer letter.
    private func waitForKhmerSuggestion(_ app: XCUIApplication) -> String {
        let slot = identified(app, "suggestion-slot-1")
        guard slot.waitForExistence(timeout: 8) else { return "" }
        let khmer = CharacterSet(charactersIn: "\u{1780}"..."\u{17FF}")
        for _ in 0..<40 {
            let label = slot.label
            if label.unicodeScalars.contains(where: { khmer.contains($0) }) { return label }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return slot.label
    }

    /// Row labels are "2, WORD". The word is everything after the comma.
    private func candidate(in label: String) -> String {
        guard let comma = label.firstIndex(of: ",") else { return "" }
        return label[label.index(after: comma)...].trimmingCharacters(in: .whitespaces)
    }

    private func delete(_ word: String, from field: XCUIElement, in app: XCUIApplication) {
        let key = keyboardKey(app, "key-delete")
        var left = max(word.count + 12, 8)
        while fieldText(field).contains(word), left > 0 {
            tap(key)
            left -= 1
        }
    }

    private func findField(_ app: XCUIApplication) -> XCUIElement {
        let field = app.descendants(matching: .any)["try-field"]
        for _ in 0..<4 {
            if field.waitForExistence(timeout: 3), field.isHittable { return field }
            app.swipeUp()
        }
        XCTAssertTrue(field.waitForExistence(timeout: 5), "the try field was not on screen")
        return field
    }

    private func identified(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func keyboardKey(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        let match = identified(app, identifier)
        if match.waitForExistence(timeout: 8) { return match }
        let seen = app.descendants(matching: .any).allElementsBoundByIndex.prefix(40).map(\.identifier).filter { !$0.isEmpty }
        XCTFail("no \(identifier). system keyboard \(app.keyboards.firstMatch.exists). ids: \(seen.joined(separator: " | "))")
        return match
    }

    /// TouchLayer covers the keys, so a hit-test tap can miss the control underneath. Tap its centre.
    private func tap(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    private func fieldText(_ field: XCUIElement) -> String {
        field.value as? String ?? ""
    }

    private func waitUntil(timeout: TimeInterval, _ check: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if check() { return true }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return check()
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(appearance)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
