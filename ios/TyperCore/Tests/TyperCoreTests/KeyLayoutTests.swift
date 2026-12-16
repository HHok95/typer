import CoreText
import XCTest

@testable import TyperCore

final class KeyLayoutTests: XCTestCase {
    let w: CGFloat = 390
    var letters: [Key] { KeyLayout.keys(width: w, page: .letters, upper: false, globe: true) }

    func key(_ a: KeyAction, in keys: [Key]) -> Key { keys.first { $0.action == a }! }

    func testPointInsideKeyHitsIt() {
        let g = key(.char("g"), in: letters)
        XCTAssertEqual(KeyLayout.hit(CGPoint(x: g.rect.midX, y: g.rect.midY), in: letters)?.action, .char("g"))
    }

    func testGapBetweenKeysResolvesToNearestNeighbour() {
        let q = key(.char("q"), in: letters), wk = key(.char("w"), in: letters)
        let mid = (q.rect.maxX + wk.rect.minX) / 2
        XCTAssertEqual(KeyLayout.hit(CGPoint(x: mid - 1, y: q.rect.midY), in: letters)?.action, .char("q"))
        XCTAssertEqual(KeyLayout.hit(CGPoint(x: mid + 1, y: q.rect.midY), in: letters)?.action, .char("w"))
    }

    func testGapBetweenRowsResolvesToNearestRow() {
        let q = key(.char("q"), in: letters)
        XCTAssertEqual(KeyLayout.hit(CGPoint(x: q.rect.midX, y: q.rect.maxY + 1), in: letters)?.action, .char("q"))
    }

    func testLeftOfRowTwoIsA() {
        let a = key(.char("a"), in: letters)
        XCTAssertEqual(KeyLayout.hit(CGPoint(x: 2, y: a.rect.midY), in: letters)?.action, .char("a"))
        XCTAssertEqual(KeyLayout.hit(CGPoint(x: w - 1, y: a.rect.midY), in: letters)?.action, .char("l"))
    }

    func testOutsideTheViewStillResolves() {
        XCTAssertNotNil(KeyLayout.hit(CGPoint(x: -50, y: 9999), in: letters))
        XCTAssertNil(KeyLayout.hit(.zero, in: []))
    }

    func testRowsFitTheWidthAndKeyboardHeight() {
        for page in [KeyPage.letters, .numbers, .symbols] {
            let ks = KeyLayout.keys(width: w, page: page, upper: false, globe: true)
            XCTAssertEqual(ks.map(\.rect.maxX).max()!, w - KeyLayout.margin, accuracy: 0.01)
            XCTAssertEqual(ks.map(\.rect.minX).min()!, KeyLayout.margin, accuracy: 0.01)
            XCTAssertLessThanOrEqual(ks.map(\.rect.maxY).max()!, KeyLayout.height + 0.01)
            assertNoOverlap(ks, width: w)
        }
    }

    func testShiftShowsUppercaseAndGlobeIsOptional() {
        let up = KeyLayout.keys(width: w, page: .letters, upper: true, globe: false)
        XCTAssertTrue(up.contains { $0.action == .char("Q") })
        XCTAssertFalse(up.contains { $0.action == .globe })
        XCTAssertFalse(up.contains { $0.action == .char("q") })
    }

    func testNoModeKeySlotOrPunctuationBar() {
        for khmer in [false, true] {
            let ks = KeyLayout.keys(width: w, page: .letters, upper: false, globe: true, khmer: khmer)
            XCTAssertFalse(ks.contains { $0.action == .globe && $0.rect.minY < KeyLayout.rowsTop })
            let actions = ks.map(\.action)
            XCTAssertFalse(actions.contains(.dismiss))
            XCTAssertTrue(actions.contains(.space))
            XCTAssertTrue(actions.contains(.returnKey))
            // The old punctuation row sat above the letter keys. The Khmer layout may still type those marks as letters.
            XCTAssertFalse(ks.contains {
                guard case .char(let s) = $0.action else { return false }
                return KeyLayout.khmerPunctuation.contains(s) && $0.rect.minY < KeyLayout.rowsTop
            })
            if !khmer {
                XCTAssertFalse(ks.contains { if case .char(let s) = $0.action { KeyLayout.khmerPunctuation.contains(s) } else { false } })
            }
        }
    }

    func testKhmerLayoutHasFourRowsOfTwelveNoModeKeyAndFitsItsHeight() {
        let ks = KeyLayout.keys(width: w, page: .letters, upper: false, globe: true, khmer: true)
        let rows = Dictionary(grouping: ks.filter { $0.rect.minY >= KeyLayout.rowsTop }, by: \.rect.minY).sorted { $0.key < $1.key }
        XCTAssertEqual(rows.map(\.value.count), [12, 12, 12, 12, 4])  // page, globe, space, return
        XCTAssertEqual(rows[3].value.first?.action, .shift)
        XCTAssertEqual(rows[3].value.last?.action, .backspace)
        XCTAssertEqual(rows[0].value.map(\.action), KhmerKeys.base[0].map { .char($0) })
        XCTAssertEqual(ks.map(\.rect.maxX).max()!, w - KeyLayout.margin, accuracy: 0.01)
        XCTAssertLessThanOrEqual(ks.map(\.rect.maxY).max()!, KeyLayout.khmerHeight)
        XCTAssertGreaterThan(ks.map(\.rect.maxY).max()!, KeyLayout.height)
    }

    func testBottomRowIs123SpaceAndReturn() {
        for khmer in [false, true] {
            for globe in [false, true] {
                let ks = KeyLayout.keys(width: 375, page: .letters, upper: false, globe: globe, khmer: khmer)
                let row = ks.filter { $0.rect.minY == ks.map(\.rect.minY).max()! }.sorted { $0.rect.minX < $1.rect.minX }
                XCTAssertEqual(row.first?.action, .page)
                let expected: [KeyAction] = globe ? [.page, .globe, .space, .returnKey] : [.page, .space, .returnKey]
                XCTAssertEqual(row.map(\.action), expected)
                for (a, b) in zip(row, row.dropFirst()) { XCTAssertLessThan(a.rect.maxX, b.rect.minX) }
                XCTAssertGreaterThanOrEqual(row.first { $0.action == .space }!.rect.width, 100)
            }
        }
        // Light and dark share these frames. 123 / space / return is 23 / 47 / 23 of the three keys.
        assertBottomShares(width: 390, metrics: .phone)
        assertBottomShares(width: 440, metrics: .phoneLarge)
        assertBottomShares(width: 320, metrics: .phoneHome)
        let wide = KeyLayout.keys(width: 390, page: .letters, upper: false, globe: false)
        let page = wide.filter { $0.action == .page }.max { $0.rect.minY < $1.rect.minY }!
        let withGlobe = KeyLayout.keys(width: 390, page: .letters, upper: false, globe: true)
        let pageGlobe = withGlobe.filter { $0.action == .page }.max { $0.rect.minY < $1.rect.minY }!
        XCTAssertEqual(pageGlobe.rect.width, page.rect.width, accuracy: 0.15)
        XCTAssertGreaterThanOrEqual(withGlobe.first { $0.action == .space }!.rect.width, 100)
        let land = KeyLayout.keys(width: 844, page: .letters, upper: false, globe: false, metrics: .phoneLandscape)
        let landRow = land.filter { $0.rect.minY == land.map(\.rect.minY).max()! }.sorted { $0.rect.minX < $1.rect.minX }
        XCTAssertEqual(landRow.map(\.action), [.page, .space, .returnKey])
        let landGlobe = KeyLayout.keys(width: 844, page: .letters, upper: false, globe: true, metrics: .phoneLandscape)
        let globeRow = landGlobe.filter { $0.rect.minY == landGlobe.map(\.rect.minY).max()! }.sorted { $0.rect.minX < $1.rect.minX }
        XCTAssertEqual(globeRow.map(\.action), [.page, .globe, .space, .returnKey])
    }

    func testKhmerShiftShowsTheShiftLayerInTheSameShape() {
        XCTAssertEqual(KhmerKeys.shift.map(\.count), KhmerKeys.base.map(\.count))
        let ks = KeyLayout.keys(width: w, page: .letters, upper: true, globe: true, khmer: true)
        let rows = Dictionary(grouping: ks, by: \.rect.minY).sorted { $0.key < $1.key }
        XCTAssertEqual(rows.map(\.value.count), [12, 12, 12, 12, 4])
        for i in 0..<4 {
            let chars = rows[i].value.map(\.action).filter { $0 != .shift && $0 != .backspace }
            XCTAssertEqual(chars, KhmerKeys.shift[i].map { .char($0) })
        }
        XCTAssertEqual(rows[3].value.first?.action, .shift)
        XCTAssertEqual(rows[3].value.last?.action, .backspace)
    }

    /// Every Khmer character (U+1780–17DD, U+17E0–17E9) types from base, shift or a long-press list.
    func testKhmerLettersAreReachable() {
        let excluded: Set<UInt32> = [
            0x17A3, 0x17A4, 0x17D3,  // ឣ ឤ ៓: deprecated by Unicode
            0x17B4, 0x17B5,  // inherent vowels: Unicode says don't use
        ]
        let layers = (KhmerKeys.base + KhmerKeys.shift).joined()
        let typed = Set((layers + layers.flatMap { KhmerKeys.longPress[$0] ?? [] }).flatMap(\.unicodeScalars).map(\.value))
        for v: UInt32 in Array(0x1780...0x17DD) + Array(0x17E0...0x17E9) where !excluded.contains(v) {
            XCTAssertTrue(typed.contains(v), String(format: "U+%04X", v))
        }
        XCTAssertTrue(excluded.isDisjoint(with: typed))
    }

    /// #79's lists in definition order, plus ៑ on ្ (ours).
    func testLongPressListsMatchTheKeyMap() {
        XCTAssertEqual(KhmerKeys.longPress, [
            "១": ["1", "៱"], "២": ["2", "៲"], "៣": ["3", "៳"], "៤": ["4", "៴"], "៥": ["5", "៵"],
            "៦": ["6", "៶"], "៧": ["7", "៷"], "៨": ["8", "៸"], "៩": ["9", "៹"], "០": ["0", "៰"],
            "ឥ": ["ឦ"], "ឲ": ["ឱ"], "ឪ": ["ឧ", "ឱ", "ឳ", "ឩ", "ឨ"], "ឮ": ["ឭ", "ឰ"], "៊": ["៘"],
            "៛": ["$", "€"], "%": ["៖"], "៍": ["៙"], "័": ["៚"], "៏": ["ៗ"], "(": ["{", "«"], ")": ["}", "»"],
            "៌": ["×"], "ឈ": ["ៜ"], "ឺ": ["៝"], "ឬ": ["ឫ"], "ះ": ["ៈ"], "គ": ["ឝ"], "ព": ["ឞ"],
            "!": ["\u{200D}"], "ៗ": ["\u{200C}"], "្": ["\u{17D1}"],
        ])
        XCTAssertEqual(KhmerKeys.optionLabel(for: "\u{200D}"), "ZWJ")
        XCTAssertEqual(KhmerKeys.optionLabel(for: "\u{200C}"), "ZWNJ")
        XCTAssertEqual(KhmerKeys.optionLabel(for: "៑"), "៑")
    }

    func testOnlyKhmerLettersHaveLongPress() {
        let base = KeyLayout.keys(width: w, page: .letters, upper: false, globe: true, khmer: true)
        let shift = KeyLayout.keys(width: w, page: .letters, upper: true, globe: true, khmer: true)
        XCTAssertEqual(key(.char("ឪ"), in: base).longPress, ["ឧ", "ឱ", "ឳ", "ឩ", "ឨ"])
        XCTAssertEqual(key(.char("!"), in: shift).longPress, ["\u{200D}"])
        XCTAssertEqual(key(.char("ក"), in: base).longPress, [])
        let sing = KeyLayout.keys(width: w, page: .letters, upper: false, globe: true)
        XCTAssertEqual(key(.char("e"), in: sing).longPress, ["è", "é", "ê", "ë", "ē", "ė", "ę"])
        XCTAssertEqual(key(.char("E"), in: KeyLayout.keys(width: w, page: .letters, upper: true, globe: false)).longPress.first, "È")
    }

    func testPanelRunsFromTheKeyTowardTheWiderSideAndStaysInside() {
        for upper in [false, true] {
            let ks = KeyLayout.keys(width: w, page: .letters, upper: upper, globe: true, khmer: true)
            for k in ks where !k.longPress.isEmpty {
                let p = LongPressPanel(key: k, width: w)
                XCTAssertEqual(p.options.count, k.longPress.count + 1)
                XCTAssertGreaterThanOrEqual(p.cells.map(\.minX).min()!, KeyLayout.margin - 0.01)
                XCTAssertLessThanOrEqual(p.cells.map(\.maxX).max()!, w - KeyLayout.margin + 0.01)
                XCTAssertGreaterThanOrEqual(p.cells[0].minY, 0)
                XCTAssertLessThanOrEqual(p.cells[0].maxY, k.rect.minY)
                XCTAssertEqual(p.index(at: k.rect.midX), 0, "\(k.action)")  // release without sliding: the key itself
            }
        }
        let base = KeyLayout.keys(width: w, page: .letters, upper: false, globe: true, khmer: true)
        let left = LongPressPanel(key: key(.char("១"), in: base), width: w)
        XCTAssertEqual(left.options, ["១", "1", "៱"])
        XCTAssertEqual(left.cells[0].minX, KeyLayout.margin, accuracy: 0.01)  // shifted in from the edge
        XCTAssertLessThan(left.cells[0].minX, left.cells[1].minX)
        let right = LongPressPanel(key: key(.char("ឪ"), in: base), width: w)
        XCTAssertEqual(right.options, ["ឪ", "ឧ", "ឱ", "ឳ", "ឩ", "ឨ"])
        XCTAssertEqual(right.cells[0].maxX, w - KeyLayout.margin, accuracy: 0.01)
        XCTAssertTrue(zip(right.cells, right.cells.dropFirst()).allSatisfy { $0.minX > $1.minX })  // runs leftward
    }

    func testPanelIndexIsTheCellUnderTheFingerClampedAtTheEnds() {
        func panel(x: CGFloat, width: CGFloat) -> LongPressPanel {
            LongPressPanel(key: Key(action: .char("ក"), rect: CGRect(x: x, y: 100, width: 30, height: 43), longPress: ["a", "b"]),
                           width: width)
        }
        let p = panel(x: 100, width: 400)  // cells 38 wide
        XCTAssertEqual(p.cells.map(\.minX), [96, 134, 172])
        XCTAssertEqual(p.cells[0].minY, 100 - LongPressPanel.cellHeight - 4)
        XCTAssertEqual(p.index(at: 115), 0)
        XCTAssertEqual(p.index(at: 171), 1)
        XCTAssertEqual(p.index(at: 173), 2)
        XCTAssertEqual(p.index(at: -999), 0)
        XCTAssertEqual(p.index(at: 999), 2)
        XCTAssertEqual(panel(x: 100, width: 200).cells.map(\.minX), [96, 58, 20])  // right half: leftward
        XCTAssertEqual(panel(x: 0, width: 400).cells.map(\.minX), [6.5, 44.5, 82.5])  // past the left margin: shifted in
        XCTAssertEqual(panel(x: 40, width: 150).cells.map(\.minX), [29.5, 67.5, 105.5])  // overhangs the right: shifted in
    }
}

final class KeyTouchesTests: XCTestCase {
    func k(_ c: String) -> Key { Key(action: .char(c), rect: .zero) }
    let bs = Key(action: .backspace, rect: .zero)

    func testTapFiresOnUp() {
        var t = KeyTouches<Int>()
        XCTAssertEqual(t.down(1, k("a")), [.press])
        XCTAssertEqual(t.up(1, k("a")), [.fire(.char("a"))])
    }

    func testRolloverFiresEarlierKeyAtNextDown() {
        var t = KeyTouches<Int>()
        _ = t.down(1, k("a"))
        XCTAssertEqual(t.down(2, k("b")), [.fire(.char("a")), .press])
        XCTAssertEqual(t.up(1, k("a")), [])
        XCTAssertEqual(t.up(2, k("b")), [.fire(.char("b"))])
    }

    func testSlideFiresKeyUnderFingerAtLift() {
        var t = KeyTouches<Int>()
        _ = t.down(1, k("a"))
        _ = t.move(1, k("b"))
        XCTAssertEqual(t.pressed, [k("b")])
        XCTAssertEqual(t.up(1, k("b")), [.fire(.char("b"))])
    }

    func testCancelFiresNothing() {
        var t = KeyTouches<Int>()
        _ = t.down(1, k("a"))
        XCTAssertEqual(t.cancel(1), [])
        XCTAssertEqual(t.up(1, k("a")), [])
        XCTAssertEqual(t.pressed, [])
    }

    func testBackspaceFiresAtDownAndRepeatsUntilUp() {
        var t = KeyTouches<Int>()
        XCTAssertEqual(t.down(1, bs), [.press, .fire(.backspace), .startRepeat])
        XCTAssertEqual(t.up(1, bs), [.stopRepeat])
    }

    func testAnotherTouchStopsBackspaceRepeatWithoutFiringAgain() {
        var t = KeyTouches<Int>()
        _ = t.down(1, bs)
        XCTAssertEqual(t.down(2, k("a")), [.stopRepeat, .press])
    }

    func testSlidingOffBackspaceStopsRepeat() {
        var t = KeyTouches<Int>()
        _ = t.down(1, bs)
        XCTAssertEqual(t.move(1, k("a")), [.stopRepeat])
        XCTAssertEqual(t.up(1, k("a")), [.fire(.char("a"))])
    }
}

extension KeyLayoutTests {
    func assertNoOverlap(_ keys: [Key], width: CGFloat) {
        let rows = Dictionary(grouping: keys, by: { ($0.rect.minY * 2).rounded() / 2 })
        for row in rows.values {
            let sorted = row.sorted { $0.rect.minX < $1.rect.minX }
            for (a, b) in zip(sorted, sorted.dropFirst()) {
                XCTAssertLessThanOrEqual(a.rect.maxX, b.rect.minX + 0.05, "\(a.action) overlaps \(b.action)")
            }
        }
        for key in keys {
            XCTAssertGreaterThanOrEqual(key.rect.minX, -0.05)
            XCTAssertLessThanOrEqual(key.rect.maxX, width + 0.05)
            XCTAssertGreaterThan(key.rect.width, 1)
        }
    }

    func testKhmerPunctuationIsOnBothSymbolPagesAndThePeriodKey() {
        for page in [KeyPage.numbers, .symbols] {
            let ks = KeyLayout.keys(width: w, page: page, upper: false, globe: false)
            for mark in KeyLayout.khmerPunctuation {
                XCTAssertNotNil(ks.first { $0.action == .char(mark) }, "\(mark) on \(page)")
            }
            XCTAssertEqual(key(.char("."), in: ks).longPress, ["…", "។", "៕", "ៗ", "៖"])
        }
        let numbers = KeyLayout.keys(width: w, page: .numbers, upper: false, globe: false)
        XCTAssertEqual(key(.char("ៗ"), in: numbers).longPress, ["@"])
        XCTAssertEqual(key(.char("។"), in: numbers).longPress, ["$", "€", "¢"])
    }

    func testEmailUrlAndPadsKeepAUsableBottomRow() {
        let email = KeyLayout.keys(width: w, page: .letters, upper: false, globe: true, form: .email)
        XCTAssertTrue(email.contains { $0.action == .char("@") })
        XCTAssertTrue(email.contains { $0.action == .char(".") })
        XCTAssertGreaterThanOrEqual(key(.space, in: email).rect.width, 60)
        assertNoOverlap(email, width: w)

        let url = KeyLayout.keys(width: w, page: .letters, upper: false, globe: false, form: .url)
        XCTAssertTrue(url.contains { $0.action == .char(".com") })
        XCTAssertTrue(url.contains { $0.action == .char("/") })
        XCTAssertGreaterThanOrEqual(key(.space, in: url).rect.width, 60)
        assertNoOverlap(url, width: w)

        let search = KeyLayout.keys(width: w, page: .letters, upper: false, globe: true, form: .webSearch)
        XCTAssertTrue(search.contains { $0.action == .char(".") })
        XCTAssertGreaterThanOrEqual(key(.space, in: search).rect.width, 60)
        assertNoOverlap(search, width: w)

        for form in [KeyForm.numberPad, .decimalPad, .phonePad] {
            let pad = KeyLayout.keys(width: w, page: .letters, upper: false, globe: false, form: form)
            XCTAssertTrue(pad.contains { $0.action == .char("5") })
            XCTAssertTrue(pad.contains { $0.action == .backspace })
            XCTAssertFalse(pad.contains { $0.action == .returnKey })
            assertNoOverlap(pad, width: w)
            XCTAssertLessThanOrEqual(pad.map(\.rect.maxY).max()!, KeyLayout.height + 0.01)
        }
        XCTAssertTrue(KeyLayout.keys(width: w, page: .letters, upper: false, globe: false, form: .phonePad).contains { $0.action == .char("#") })
        XCTAssertTrue(KeyLayout.keys(width: w, page: .letters, upper: false, globe: false, form: .decimalPad).contains { $0.action == .char(".") })
    }

    func testLandscapeAndPadDoNotOverlap() {
        let land = KeyMetrics.phoneLandscape
        let ks = KeyLayout.keys(width: 844, page: .letters, upper: false, globe: true, metrics: land)
        assertNoOverlap(ks, width: 844)
        XCTAssertEqual(ks.map(\.rect.maxY).max()!, land.strip + 3 * (land.keyHeight + land.rowGap) + land.keyHeight, accuracy: 0.05)
        XCTAssertLessThanOrEqual(ks.map(\.rect.maxY).max()!, land.height(extraRow: false))

        let pad = KeyMetrics.pad(short: 834, landscape: false, floating: false)
        let ipad = KeyLayout.keys(width: 834, page: .letters, upper: false, globe: true, metrics: pad)
        assertNoOverlap(ipad, width: 834)
        XCTAssertTrue(ipad.contains { $0.action == .dismiss })
        XCTAssertGreaterThanOrEqual(key(.space, in: ipad).rect.width, 80)
    }

    func testPhoneMetricsMatchTheMeasuredHeights() {
        XCTAssertEqual(KeyMetrics.phone.height(extraRow: false), 259, accuracy: 0.01)
        XCTAssertEqual(KeyMetrics.phoneLarge.height(extraRow: false), 269, accuracy: 0.01)
        XCTAssertEqual(KeyMetrics.phoneLandscape.height(extraRow: false), 187.333, accuracy: 0.01)
        XCTAssertEqual(KeyMetrics.resolve(width: 390, screen: CGSize(width: 390, height: 844), pad: false, compact: false).keyHeight, 43)
        XCTAssertEqual(KeyMetrics.resolve(width: 430, screen: CGSize(width: 430, height: 932), pad: false, compact: false).keyHeight, 45)
        XCTAssertEqual(KeyMetrics.resolve(width: 844, screen: CGSize(width: 390, height: 844), pad: false, compact: true).keyHeight, 82.0 / 3, accuracy: 0.01)
        XCTAssertTrue(KeyMetrics.resolve(width: 320, screen: CGSize(width: 834, height: 1194), pad: true, compact: false).keyHeight < 40)
    }

    func testTrackpadStepsPerClusterAndLineCarryingRemainders() {
        var t = Trackpad(at: CGPoint(x: 100, y: 100))
        XCTAssertEqual(t.move(to: CGPoint(x: 100 + Trackpad.stepX * 2.5, y: 100 + Trackpad.stepY * 1.5)).dx, 2)
        let m = t.move(to: CGPoint(x: 100 + Trackpad.stepX * 3, y: 100 + Trackpad.stepY * 2))
        XCTAssertEqual(m.dx, 1); XCTAssertEqual(m.dy, 1)  // remainders carried
        let b = t.move(to: CGPoint(x: 100 - Trackpad.stepX * 3, y: 100 - Trackpad.stepY * 2))
        XCTAssertEqual(b.dx, -6); XCTAssertEqual(b.dy, -4)
    }

    func testTrackpadAcceleratesWithSpeed() {
        var slow = Trackpad(at: .zero), fast = Trackpad(at: .zero)
        XCTAssertEqual(slow.move(to: CGPoint(x: 70, y: 0), dt: 1).dx, 10)
        XCTAssertEqual(fast.move(to: CGPoint(x: 70, y: 0), dt: 0.05).dx, 20)
    }

    func testLineOffsetKeepsColumnAndClampsAtContextEdges() {
        XCTAssertEqual(lineOffset(before: "abc\nde", after: "f\nxy", lines: -1), -4)   // col 2 -> "ab|c" start 0 + 2
        XCTAssertEqual(lineOffset(before: "abcd\nef", after: "", lines: -1), -5)        // col 2 of "abcd"
        XCTAssertEqual(lineOffset(before: "ab\ncdef", after: "", lines: -1), -5)        // col 4 clamps to 2
        XCTAssertEqual(lineOffset(before: "abc", after: "", lines: -1), -3)             // no newline: start of text
        XCTAssertEqual(lineOffset(before: "ab", after: "c\nxyz", lines: 1), 4)          // col 2 -> "xy"
        XCTAssertEqual(lineOffset(before: "abcd", after: "\nx", lines: 1), 2)           // clamps to the short line's end
        XCTAssertEqual(lineOffset(before: "a", after: "bc", lines: 1), 2)               // no newline: end of text
        XCTAssertEqual(lineOffset(before: nil, after: nil, lines: 1), 0)
        // wrapped: a hard line of 10 clusters taken to wrap every 4
        XCTAssertEqual(lineOffset(before: "abcdef", after: "ghij", lines: -1, wrap: 4), -4)    // row 1 col 2 -> row 0 col 2
        XCTAssertEqual(lineOffset(before: "ab", after: "cdefghij", lines: 1, wrap: 4), 4)      // row 0 -> row 1
        XCTAssertEqual(lineOffset(before: "abcdefghi", after: "j", lines: 1, wrap: 4), 1)      // last row: end of text
        XCTAssertEqual(lineOffset(before: "ab", after: "cdefg\nxy", lines: 1, wrap: 4), 4)     // row 1 of "abcdefg" ends at 7: col 2 -> 6
        XCTAssertEqual(lineOffset(before: "abcdefg\nx", after: "", lines: -1, wrap: 4), -4)    // col 1 -> last row of the line above (4+1)
        XCTAssertEqual(lineOffset(before: "ខ្ញុំទៅ", after: "", lines: -1, wrap: 1), -"ទៅ".utf16.count)  // a coeng stack is one cluster
    }

    /// Phone portrait only. 123 and return match, and the space bar is the wide key between them.
    func assertBottomShares(width: CGFloat, metrics: KeyMetrics) {
        let ks = KeyLayout.keys(width: width, page: .letters, upper: false, globe: false, metrics: metrics)
        let row = ks.filter { $0.rect.minY == ks.map(\.rect.minY).max()! }
        let page = row.first { $0.action == .page }!
        let space = row.first { $0.action == .space }!
        let ret = row.first { $0.action == .returnKey }!
        let sum = page.rect.width + space.rect.width + ret.rect.width
        XCTAssertEqual(page.rect.width / sum, 23.0 / 93, accuracy: 0.002, "123 on \(width)")
        XCTAssertEqual(space.rect.width / sum, 47.0 / 93, accuracy: 0.002, "space on \(width)")
        XCTAssertEqual(ret.rect.width / sum, 23.0 / 93, accuracy: 0.002, "return on \(width)")
        XCTAssertEqual(page.rect.width, ret.rect.width, accuracy: 0.05)
        XCTAssertEqual(space.rect.minX, page.rect.maxX + metrics.gap, accuracy: 0.05)
        XCTAssertEqual(ret.rect.maxX, width - metrics.side, accuracy: 0.05)
        XCTAssertGreaterThan(page.rect.width / width, 0.20)
        XCTAssertLessThan(page.rect.width / width, 0.26)
    }

    func testSuggestionListIsAHalfWidthCard() {
        let width: CGFloat = 393
        let height = KeyMetrics.phone.height(extraRow: false)
        let frame = SuggestionList.frame(metrics: .phone, keyboardHeight: height, width: width)
        XCTAssertEqual(frame.minX, SuggestionList.cardInset)
        XCTAssertEqual(frame.width, width * SuggestionList.widthRatio, accuracy: 0.01)
        XCTAssertLessThan(frame.maxX, width * 0.65)
        XCTAssertEqual(frame.minY, KeyMetrics.phone.strip, accuracy: 0.01)
        XCTAssertEqual(SuggestionList.rowHeight, 44, accuracy: 0.01)
        XCTAssertEqual(frame.height, SuggestionList.cardHeight, accuracy: 0.01)
        XCTAssertEqual(SuggestionList.cardHeight, SuggestionList.rowHeight * 3.5, accuracy: 0.01)
        XCTAssertEqual(frame.height, 154, accuracy: 0.01)
        let keys = KeyLayout.keys(width: width, page: .letters, upper: false, globe: false)
        let bottomRow = keys.map(\.rect.minY).max() ?? 0
        XCTAssertLessThan(frame.maxY, bottomRow)
        XCTAssertEqual(SuggestionList.cornerRadius, 12, accuracy: 0.01)
        let row = SuggestionList.rowFrame(index: 1, in: frame, offset: 0)
        XCTAssertEqual(row.height, SuggestionList.rowHeight, accuracy: 0.01)
        XCTAssertEqual(row.height, 44, accuracy: 0.01)
        XCTAssertEqual(row.minY, frame.minY + 44, accuracy: 0.01)
        XCTAssertTrue(frame.contains(CGPoint(x: row.midX, y: row.midY)), "row 2 sits inside the 154 pt card")
    }

    /// Idle and typing. The typing cells come from the measured widths.
    func testSuggestionBarSlotsFollowIdleAndTyping() {
        XCTAssertEqual(
            SuggestionBar.slots(typed: false, suggestionCount: 0, paste: false, hint: true, clipboard: true),
            [.englishToggle, .khmerToggle, .hint, .clipboard])
        XCTAssertEqual(
            SuggestionBar.slots(typed: false, suggestionCount: 0, paste: false, hint: false, clipboard: true),
            [.englishToggle, .khmerToggle, .resting, .clipboard])
        XCTAssertEqual(
            SuggestionBar.slots(typed: false, suggestionCount: 0, paste: true, hint: true, clipboard: false),
            [.englishToggle, .khmerToggle, .paste])
        XCTAssertEqual(
            SuggestionBar.slots(typed: true, suggestionCount: 9, paste: false, hint: false, clipboard: true),
            [.count, .quotedInput, .topCandidate, .secondCandidate])
        XCTAssertEqual(
            SuggestionBar.slots(typed: true, suggestionCount: 1, paste: false, hint: false, clipboard: false),
            [.count, .quotedInput, .topCandidate])
        XCTAssertEqual(
            SuggestionBar.slots(typed: true, suggestionCount: 0, paste: false, hint: true, clipboard: true),
            [.quotedInput])

        let wide = SuggestionBar.typingFrames(barWidth: 393, chip: 40, quoted: 80, top: 70, second: 60, divider: 1, hasSecond: true)
        XCTAssertEqual(wide.map(\.slot), [.count, .quotedInput, .topCandidate, .secondCandidate])
        XCTAssertEqual(wide[0].width, SuggestionBar.chipMinWidth, accuracy: 0.01)
        let third = SuggestionBar.textCell(barWidth: 393, chipW: SuggestionBar.chipMinWidth, divider: 1, textCount: 3)
        XCTAssertEqual(wide[1].width, third, accuracy: 0.01)
        XCTAssertEqual(wide[2].width, third, accuracy: 0.01)
        XCTAssertLessThanOrEqual(70, SuggestionBar.contentWidth(third))

        let overflow = SuggestionBar.typingFrames(barWidth: 393, chip: 48, quoted: 40, top: 100, second: 40, divider: 1, hasSecond: true)
        XCTAssertGreaterThan(100, SuggestionBar.contentWidth(third))
        XCTAssertEqual(overflow.map(\.slot), [.count, .quotedInput, .topCandidate])
        XCTAssertEqual(
            SuggestionBar.slots(typed: true, suggestionCount: 3, paste: false, hint: false, clipboard: false,
                                barWidth: 393, chip: 48, quoted: 40, top: 100, second: 40, divider: 1),
            [.count, .quotedInput, .topCandidate])

        let narrow = SuggestionBar.typingFrames(barWidth: 375, chip: 40, quoted: 80, top: 100, second: 60, divider: 1, hasSecond: true)
        XCTAssertEqual(narrow.map(\.slot), [.count, .quotedInput, .topCandidate])
        XCTAssertEqual(narrow[2].width, 100 + SuggestionBar.cellPadding * 2, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(SuggestionBar.contentWidth(narrow[2].width), 100)
        let leftover = 375 - SuggestionBar.chipMinWidth - 2
        XCTAssertEqual(narrow[1].width, leftover - narrow[2].width, accuracy: 0.01, "the quote takes what the full-size top leaves")

        let capped = SuggestionBar.typingFrames(barWidth: 393, chip: 48, quoted: 40, top: 400, second: 40, divider: 1, hasSecond: true)
        XCTAssertEqual(capped.map(\.slot), [.count, .quotedInput, .topCandidate])
        XCTAssertEqual(capped[1].width, 0, accuracy: 0.01, "a word wider than the bar takes the leftover, and the quote is what remains")
        XCTAssertGreaterThan(capped[2].width, capped[1].width)

        XCTAssertEqual(
            SuggestionBar.slots(typed: true, suggestionCount: 9, paste: false, hint: false, clipboard: false,
                                barWidth: 393, top: 400, listOpen: true),
            [.count, .quotedInput])
        let opened = SuggestionBar.openFrames(barWidth: 393, chip: 40, divider: 1)
        XCTAssertEqual(opened.map(\.slot), [.count, .quotedInput])
        XCTAssertEqual(opened[0].width, SuggestionBar.chipMinWidth, accuracy: 0.01)
        XCTAssertEqual(opened[1].width, 393 - SuggestionBar.chipMinWidth - 1, accuracy: 0.01)

        XCTAssertFalse(SuggestionBar.showsDivider(between: .englishToggle, and: .khmerToggle))
        XCTAssertFalse(SuggestionBar.showsDivider(between: .khmerToggle, and: .hint))
        XCTAssertFalse(SuggestionBar.showsDivider(between: .hint, and: .clipboard))
        XCTAssertTrue(SuggestionBar.showsDivider(between: .quotedInput, and: .topCandidate))
        XCTAssertTrue(SuggestionBar.showsDivider(between: .count, and: .quotedInput))
        XCTAssertTrue(SuggestionBar.showsDivider(between: .topCandidate, and: .secondCandidate))
        XCTAssertEqual(SuggestionBar.dividerLength, 24)
        XCTAssertEqual(SuggestionBar.cellPadding, 12, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(SuggestionBar.chipMinWidth, 48)
        XCTAssertGreaterThanOrEqual(SuggestionBar.chipMinHeight, 44)
    }

    /// ខ្ញុំទៅផ្ទះវិញហើយ stays at 17 pt on a 375 pt bar. The cell is at least that wide, so the word is not scaled or truncated.
    func testTopCandidateKeeps17ptAt375() {
        let word = "ខ្ញុំទៅផ្ទះវិញហើយ"
        let top = systemTextWidth(word, size: SuggestionBar.candidatePointSize)
        let third = SuggestionBar.textCell(barWidth: 375, chipW: SuggestionBar.chipMinWidth, divider: 1, textCount: 3)
        XCTAssertEqual(SuggestionBar.candidatePointSize, 17)
        XCTAssertGreaterThan(top, SuggestionBar.contentWidth(third), "the 17 pt word is wider than an equal cell")
        let frames = SuggestionBar.typingFrames(
            barWidth: 375, chip: 48, quoted: 500, top: top, second: 40, divider: 1, hasSecond: true)
        XCTAssertEqual(frames.map(\.slot), [.count, .quotedInput, .topCandidate])
        let quote = frames[1]
        let cell = frames[2]
        XCTAssertGreaterThanOrEqual(SuggestionBar.contentWidth(cell.width), top)
        XCTAssertEqual(cell.width, top + SuggestionBar.cellPadding * 2, accuracy: 0.01)
        XCTAssertLessThan(SuggestionBar.contentWidth(quote.width), 500, "the quoted text is the cell that truncates")
    }

    private func systemTextWidth(_ text: String, size: CGFloat) -> CGFloat {
        let font = CTFontCreateUIFontForLanguage(.system, size, nil)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        return ceil(CTLineGetTypographicBounds(line, nil, nil, nil))
    }

    func testSuggestionListScrollsOverThePhoneKeysAndNumbersRowsFromOne() {
        let height = KeyMetrics.phone.height(extraRow: false)
        let viewport = SuggestionList.viewport(metrics: .phone, keyboardHeight: height)
        XCTAssertEqual(viewport, SuggestionList.cardHeight, accuracy: 0.01)
        XCTAssertLessThan(viewport, height - KeyMetrics.phone.strip)
        var list = SuggestionList(count: 9, offset: 0, viewport: viewport)
        XCTAssertEqual(list.row(at: 0), 0)
        XCTAssertEqual(list.row(at: SuggestionList.rowHeight - 0.1), 0)
        XCTAssertEqual(list.row(at: SuggestionList.rowHeight), 1)
        XCTAssertNil(list.row(at: -1))
        XCTAssertNil(list.row(at: viewport))
        XCTAssertGreaterThan(list.maxOffset, 0)  // nine rows do not fit, so the list scrolls
        list = list.scrolled(by: -40)
        XCTAssertEqual(list.offset, 40, accuracy: 0.01)
        XCTAssertEqual(list.row(at: 10), 1)  // 50 pt into the content is the second row, numbered 2
        list = list.scrolled(by: -10_000)
        XCTAssertEqual(list.offset, list.maxOffset, accuracy: 0.01)
        list = list.scrolled(by: 10_000)
        XCTAssertEqual(list.offset, 0, accuracy: 0.01)
        XCTAssertNil(SuggestionList(count: 0, offset: 0, viewport: viewport).row(at: 20))
        XCTAssertEqual(SuggestionList.dragStart, 12)
    }

    func testAOneSecondHoldThenLiftPicksTheRow() {
        let viewport = SuggestionList.viewport(metrics: .phone, keyboardHeight: KeyMetrics.phone.height(extraRow: false))
        let list = SuggestionList(count: 9, offset: 0, viewport: viewport)
        let touch = SuggestionTouch(y: 20, at: 0)
        XCTAssertEqual(touch.lifted(at: 20, in: list, time: 1), 0)
        var nudged = SuggestionTouch(y: 20, at: 0)
        XCTAssertNil(nudged.moved(to: 20 + SuggestionList.dragStart - 1))
        XCTAssertEqual(nudged.lifted(at: 20 + SuggestionList.dragStart - 1, in: list, time: 1), 0)
        var dragged = SuggestionTouch(y: 20, at: 0)
        XCTAssertNotNil(dragged.moved(to: 20 + SuggestionList.dragStart))
        XCTAssertNil(dragged.lifted(at: 20 + SuggestionList.dragStart, in: list, time: 1))
    }
}
