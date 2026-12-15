import XCTest
@testable import TyperCore

final class TipsTests: XCTestCase {
    func testHintShowsThreeTimesThenStops() {
        XCTAssertTrue(BarHint.shows(timesShown: 0, used: false))
        XCTAssertTrue(BarHint.shows(timesShown: 2, used: false))
        XCTAssertFalse(BarHint.shows(timesShown: 3, used: false))
        XCTAssertFalse(BarHint.shows(timesShown: 0, used: true))
        XCTAssertTrue(BarHint.text(khmer: false).contains("EN"))
        XCTAssertFalse(BarHint.text(khmer: true).isEmpty)
    }

    func testHintRecordRoundTrip() {
        let d = UserDefaults(suiteName: "tip-tests-\(UUID().uuidString)")!
        var record = HintRecord.load(d)
        XCTAssertEqual(record, HintRecord(shown: 0, used: false))
        XCTAssertTrue(record.visible)
        record.shown = 3
        record.save(d)
        XCTAssertFalse(HintRecord.load(d).visible)
        record.used = true
        record.shown = 0
        record.save(d)
        XCTAssertTrue(HintRecord.load(d).used)
    }
}

final class StockInputTests: XCTestCase {
    func testDeleteSpeedsUpThenDeletesWords() {
        XCTAssertFalse(DeletePace.pace(tick: 0).deletesWord)
        XCTAssertFalse(DeletePace.pace(tick: 17).deletesWord)
        XCTAssertTrue(DeletePace.pace(tick: 18).deletesWord)
        XCTAssertGreaterThan(DeletePace.pace(tick: 0).nanoseconds, DeletePace.pace(tick: 8).nanoseconds)
    }

    func testWordChopRemovesTheWordAndTheSpacesAfterIt() {
        XCTAssertEqual(WordChop.characters(in: "hello world"), 5)
        XCTAssertEqual(WordChop.characters(in: "hello "), 6)
        XCTAssertEqual(WordChop.characters(in: "hello  "), 7)
        XCTAssertEqual(WordChop.characters(in: ""), 0)
        XCTAssertEqual(WordChop.characters(in: "ក "), 2)
    }

    func testSecondSpaceBecomesAPeriod() {
        XCTAssertTrue(SpacePeriod.apply(before: "Hello "))
        XCTAssertTrue(SpacePeriod.apply(before: "a1 "))
        XCTAssertFalse(SpacePeriod.apply(before: "Hello"))
        XCTAssertFalse(SpacePeriod.apply(before: ". "))
        XCTAssertFalse(SpacePeriod.apply(before: " "))
        XCTAssertFalse(SpacePeriod.apply(before: nil))
    }

    func testSymbolPageReturnsToLetters() {
        XCTAssertTrue(LayerReturn.toLetters(" "))
        XCTAssertTrue(LayerReturn.toLetters("."))
        XCTAssertTrue(LayerReturn.toLetters("។"))
        XCTAssertTrue(LayerReturn.toLetters("៖"))
        XCTAssertFalse(LayerReturn.toLetters("ៗ"))
        XCTAssertFalse(LayerReturn.toLetters("1"))
        XCTAssertFalse(LayerReturn.toLetters("@"))
    }

    func testReturnKeyStaysOffOnlyWhenTheFieldIsEmpty() {
        XCTAssertTrue(ReturnGate.enabled(automatic: false, before: "", after: "", composing: false))
        XCTAssertFalse(ReturnGate.enabled(automatic: true, before: "", after: "", composing: false))
        XCTAssertTrue(ReturnGate.enabled(automatic: true, before: "a", after: "", composing: false))
        XCTAssertTrue(ReturnGate.enabled(automatic: true, before: "", after: "", composing: true))
        XCTAssertTrue(ReturnGate.enabled(automatic: true, before: nil, after: nil, composing: false))
    }

    func testLexiconReplacesTheTypedShortcut() {
        let entries = [LexiconSwap(userInput: "omw", documentText: "On my way!")]
        XCTAssertEqual(LexiconReplace.match(before: "omw", entries: entries)?.insert, "On my way!")
        XCTAssertEqual(LexiconReplace.match(before: "omw", entries: entries)?.drop, 3)
        XCTAssertEqual(LexiconReplace.match(before: "say OMW", entries: entries)?.insert, "On my way!")
        XCTAssertNil(LexiconReplace.match(before: "omw ", entries: entries))
        XCTAssertNil(LexiconReplace.match(before: "o", entries: entries))
        XCTAssertNil(LexiconReplace.match(before: "hello", entries: entries))
    }

    func testPeriodSettingDefaultsOn() {
        XCTAssertTrue(PeriodSettings.isOn(nil))
        let d = UserDefaults(suiteName: "period-\(UUID().uuidString)")!
        XCTAssertTrue(PeriodSettings.isOn(d))
        d.set(false, forKey: PeriodSettings.key)
        XCTAssertFalse(PeriodSettings.isOn(d))
    }
}
