import XCTest

@testable import TyperCore

final class LatinPasteTests: XCTestCase {
    func testInsertedIsOnlyAStrictSuffix() {
        XCTAssertEqual(LatinPaste.inserted(previous: "", current: "knhom"), "knhom")
        XCTAssertEqual(LatinPaste.inserted(previous: "say ", current: "say knhom"), "knhom")
        XCTAssertNil(LatinPaste.inserted(previous: "knhom", current: "knhom"))
        XCTAssertNil(LatinPaste.inserted(previous: "knhom", current: "kn"))
        XCTAssertNil(LatinPaste.inserted(previous: "hello", current: "world"))
    }

    func testConvertibleIsMultiCharacterAsciiWithALetter() {
        XCTAssertFalse(LatinPaste.isConvertible("a"))
        XCTAssertFalse(LatinPaste.isConvertible(" "))
        XCTAssertFalse(LatinPaste.isConvertible("!!!"))
        XCTAssertFalse(LatinPaste.isConvertible("123"))
        XCTAssertFalse(LatinPaste.isConvertible("សួស្តី"))
        XCTAssertFalse(LatinPaste.isConvertible("abស"))
        XCTAssertFalse(LatinPaste.isConvertible("ok 👍"))
        XCTAssertFalse(LatinPaste.isConvertible("ab\u{1}"))
        XCTAssertTrue(LatinPaste.isConvertible("ab"))
        XCTAssertTrue(LatinPaste.isConvertible("knhom tov"))
        XCTAssertTrue(LatinPaste.isConvertible("Hello, world!"))
        XCTAssertTrue(LatinPaste.isConvertible("knhom\ntov"))
        XCTAssertTrue(LatinPaste.isConvertible("ab\tc"))
        XCTAssertTrue(LatinPaste.isConvertible(String(repeating: "a", count: LatinPaste.maxPaste)))
        XCTAssertFalse(LatinPaste.isConvertible(String(repeating: "a", count: LatinPaste.maxPaste + 1)))
    }

    func testConvertKeepsLineBreaksAndTheSpacesAtEachEnd() {
        var seen: [String] = []
        let out = LatinPaste.convert("  knhom tov  \r\n\tsala ") { seen.append($0); return ["«\($0)»"] }
        XCTAssertEqual(seen, ["knhom tov", "sala"])
        XCTAssertEqual(out, "  «knhom tov»  \r\n\t«sala» ")
        XCTAssertEqual(LatinPaste.convert("  hi  \n", suggest: { _ in [] }), "  hi  \n")
        XCTAssertEqual(LatinPaste.convert("\n\n", suggest: { _ in ["x"] }), "\n\n")
    }

    func testReplacementRequiresThePasteStillAtTheCaret() {
        let plan = LatinPaste.replacement(before: "say knhom tov", pasted: "knhom tov", converted: "ខ្ញុំទៅ")
        XCTAssertEqual(plan, LatinPaste.Replacement(deleteCount: "knhom tov".count, insert: "ខ្ញុំទៅ"))
        XCTAssertNil(LatinPaste.replacement(before: nil, pasted: "knhom", converted: "ខ្ញុំ"))
        XCTAssertNil(LatinPaste.replacement(before: "knhom", pasted: "knhom tov", converted: "ខ្ញុំទៅ"))
        XCTAssertNil(LatinPaste.replacement(before: "knhom tov!", pasted: "knhom tov", converted: "ខ្ញុំទៅ"))
        XCTAssertNil(LatinPaste.replacement(before: "knhom tov", pasted: "", converted: "ខ្ញុំ"))
    }
}

final class PasteWatchTests: XCTestCase {
    let doc = UUID()

    private func watch(_ before: String = "", _ after: String = "") -> PasteWatch {
        var w = PasteWatch()
        w.baseline(before: before, after: after, document: doc)
        return w
    }

    func testFirstSightOfTheFieldIsNotAPaste() {
        var w = PasteWatch()
        var calls = 0
        w.textChanged(before: "knhom tov", after: "", document: doc, secure: false) { _ in calls += 1; return "ខ្ញុំទៅ" }
        XCTAssertNil(w.offer)
        XCTAssertEqual(calls, 0)
    }

    func testMultiCharacterLatinPasteOffersKhmer() {
        var w = watch()
        w.textChanged(before: "knhom tov", after: "", document: doc, secure: false) { _ in "ខ្ញុំទៅ" }
        XCTAssertEqual(w.offer, PasteOffer(pasted: "knhom tov", converted: "ខ្ញុំទៅ"))
        XCTAssertEqual(w.offer?.preview, "ខ្ញុំទៅ")
    }

    func testSingleCharacterTypingDoesNotOfferAndDismisses() {
        var w = watch()
        var calls = 0
        w.textChanged(before: "knhom tov", after: "", document: doc, secure: false) { _ in calls += 1; return "ខ្ញុំទៅ" }
        XCTAssertEqual(calls, 1)
        w.textChanged(before: "knhom tovx", after: "", document: doc, secure: false) { _ in calls += 1; return "ខ្ញុំ" }
        XCTAssertNil(w.offer)
        XCTAssertEqual(calls, 1)
    }

    func testKhmerAndUnchangedLatinDoNotOffer() {
        var khmer = watch()
        var calls = 0
        khmer.textChanged(before: "សួស្តី", after: "", document: doc, secure: false) { _ in calls += 1; return "ខ្ញុំ" }
        XCTAssertNil(khmer.offer)
        XCTAssertEqual(calls, 0)

        var same = watch()
        same.textChanged(before: "hello", after: "", document: doc, secure: false) { _ in calls += 1; return "hello" }
        XCTAssertNil(same.offer)
        XCTAssertEqual(calls, 1)
    }

    func testASecondPasteReplacesTheOffer() {
        var w = watch()
        w.textChanged(before: "knhom", after: "", document: doc, secure: false) { _ in "ខ្ញុំ" }
        w.textChanged(before: "knhom hello", after: "", document: doc, secure: false) { _ in "សួស្តី" }
        XCTAssertEqual(w.offer?.pasted, " hello")
        XCTAssertEqual(w.offer?.converted, "សួស្តី")
    }

    func testSecureFieldNeverOffers() {
        var w = watch()
        var calls = 0
        w.textChanged(before: "knhom tov", after: "", document: doc, secure: true) { _ in calls += 1; return "ខ្ញុំទៅ" }
        XCTAssertNil(w.offer)
        XCTAssertEqual(calls, 0)
        w.noteClipboardPaste(text: "knhom tov", before: "knhom tov", after: "", document: doc, secure: true) { _ in calls += 1; return "ខ្ញុំទៅ" }
        XCTAssertNil(w.offer)
        XCTAssertEqual(calls, 0)
    }

    func testCaretMoveIsNotAPasteAndDismissesTheOffer() {
        var w = watch("hello", " world")
        var calls = 0
        w.textChanged(before: "hello world", after: "", document: doc, secure: false) { _ in calls += 1; return "ខ្ញុំ" }
        XCTAssertNil(w.offer)
        XCTAssertEqual(calls, 0)

        w = watch("", " tail")
        w.textChanged(before: "knhom", after: " tail", document: doc, secure: false) { _ in "ខ្ញុំ" }
        XCTAssertNotNil(w.offer)
        w.selectionChanged(before: "knhom tail", after: "", document: doc)
        XCTAssertNil(w.offer)
    }

    func testDeletionDismissesAndLeavesNoOffer() {
        var w = watch()
        w.textChanged(before: "knhom", after: "", document: doc, secure: false) { _ in "ខ្ញុំ" }
        XCTAssertNotNil(w.offer)
        w.textChanged(before: "knh", after: "", document: doc, secure: false) { _ in "ខ្ញុំ" }
        XCTAssertNil(w.offer)
    }

    func testOwnEditIsNotAPaste() {
        var w = watch()
        w.beginOwnEdit()
        w.textChanged(before: "knhom tov", after: "", document: doc, secure: false) { _ in "ខ្ញុំទៅ" }
        w.endOwnEdit(before: "knhom tov", after: "", document: doc)
        XCTAssertNil(w.offer)
        w.textChanged(before: "knhom tov hello", after: "", document: doc, secure: false) { _ in "សួស្តី" }
        XCTAssertEqual(w.offer?.pasted, " hello")
        XCTAssertEqual(w.offer?.converted, "សួស្តី")
    }

    func testSwitchingDocumentsDoesNotTreatTheNewFieldAsAPaste() {
        var w = watch()
        let other = UUID()
        var calls = 0
        w.textChanged(before: "already here", after: "", document: other, secure: false) { _ in calls += 1; return "ខ្ញុំ" }
        XCTAssertNil(w.offer)
        XCTAssertEqual(calls, 0)
        w.textChanged(before: "already here knhom", after: "", document: other, secure: false) { _ in "ខ្ញុំ" }
        XCTAssertEqual(w.offer?.pasted, " knhom")
    }

    func testSameContextKeepsTheOffer() {
        var w = watch()
        w.textChanged(before: "knhom", after: "", document: doc, secure: false) { _ in "ខ្ញុំ" }
        w.textChanged(before: "knhom", after: "", document: doc, secure: false) { _ in "ផ្សេង" }
        XCTAssertEqual(w.offer?.converted, "ខ្ញុំ")
    }

    func testClipboardPasteOffersOnlyWhenTheCaretStillFollowsIt() {
        var w = watch()
        w.noteClipboardPaste(text: "knhom tov", before: "xx knhom tov", after: "", document: doc, secure: false) { _ in "ខ្ញុំទៅ" }
        XCTAssertEqual(w.offer?.pasted, "knhom tov")
        XCTAssertEqual(w.offer?.converted, "ខ្ញុំទៅ")
        w.noteClipboardPaste(text: "knhom tov", before: "knhom", after: "", document: doc, secure: false) { _ in "ខ្ញុំទៅ" }
        XCTAssertNil(w.offer)
        w.noteClipboardPaste(text: "សួស្តី", before: "សួស្តី", after: "", document: doc, secure: false) { _ in "ខ្ញុំ" }
        XCTAssertNil(w.offer)
    }

    func testDismissClearsTheOfferWithoutChangingALaterBaseline() {
        var w = watch()
        w.textChanged(before: "knhom", after: "", document: doc, secure: false) { _ in "ខ្ញុំ" }
        w.dismiss()
        XCTAssertNil(w.offer)
        w.textChanged(before: "knhom", after: "", document: doc, secure: false) { _ in "ខ្ញុំ" }
        XCTAssertNil(w.offer)
    }
}

/// The real engine, so a multi-word paste matches a typed Phrase's top Suggestion.
final class PasteEngineTests: XCTestCase {
    func testEngineRendersWordsPunctuationAndOuterSpace() {
        let engine = Engine(dataDir: ComposerTests.dataDir, userDir: nil)
        XCTAssertTrue(engine.loaded, "run python3 data/build.py and cargo build --release --manifest-path engine/Cargo.toml")
        let suggest = { engine.suggest($0, 1) }
        XCTAssertEqual(LatinPaste.convert("knhom tov sala rean", suggest: suggest), "ខ្ញុំទៅសាលារៀន")
        XCTAssertEqual(LatinPaste.convert("knhom, tov te?", suggest: suggest), "ខ្ញុំ, ទៅទេ?")
        XCTAssertEqual(LatinPaste.convert("  thank you bong\n", suggest: suggest), "  thank you បង\n")
        XCTAssertEqual(LatinPaste.convert("mean 3 nak", suggest: suggest), "មាន 3 អ្នក")
        XCTAssertEqual(LatinPaste.convert("knhom\ntov", suggest: suggest), "ខ្ញុំ\nទៅ")
    }

    func testConvertLatinDoesNotTouchTheOpenPhraseOrLearn() throws {
        let proxy = FakeProxy()
        let user = FileManager.default.temporaryDirectory.appendingPathComponent("typer-paste-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: user) }
        let spy = Spy(Engine(dataDir: ComposerTests.dataDir, userDir: user.path))
        let composer = Composer(engine: spy, proxy: proxy, scheduler: .immediate)
        if composer.mode == "EN" { _ = composer.toggleMode() }
        XCTAssertTrue(spy.engine.loaded)
        XCTAssertTrue(composer.key("k"))
        let doc = proxy.doc
        let typed = composer.typed
        let suggests = spy.suggests
        XCTAssertEqual(composer.convertLatin("knhom tov sala rean"), "ខ្ញុំទៅសាលារៀន")
        XCTAssertEqual(composer.typed, typed)
        XCTAssertEqual(proxy.doc, doc)
        XCTAssertEqual(spy.picks, [])
        XCTAssertGreaterThan(spy.suggests, suggests)
    }
}
