import CoreGraphics
import Foundation

/// The numbered candidate card that opens from the count chip. Three rows show, and the top of the fourth.
/// A touch inside the list belongs to the list. A lift inserts the row. A vertical drag scrolls.
/// How long the finger stays down does not matter, so a slow tap does not open the key underneath.
public struct SuggestionList: Equatable {
    public static let rowHeight: CGFloat = 44
    /// Travel below this stays a tap. At this distance the finger is scrolling.
    public static let dragStart: CGFloat = 12
    /// 3.5 rows of 44 pt. The card shows three rows and the top half of the fourth.
    public static let cardHeight: CGFloat = 154
    /// The card hangs just inside the left edge, under the count chip.
    public static let cardInset: CGFloat = 6
    /// About half the keyboard. The rest of the keys stay visible beside it.
    public static let widthRatio: CGFloat = 0.5
    public static let cornerRadius: CGFloat = 12

    public var count: Int
    public var offset: CGFloat
    public var viewport: CGFloat

    public init(count: Int, offset: CGFloat, viewport: CGFloat) {
        self.count = count
        self.offset = offset
        self.viewport = viewport
    }

    /// 154 pt, or less when the keyboard is shorter than that.
    public static func viewport(metrics: KeyMetrics, keyboardHeight: CGFloat) -> CGFloat {
        let room = max(0, keyboardHeight - metrics.strip - cardInset)
        return min(cardHeight, room)
    }

    /// A card under the count chip. `x` is the left edge. The width is about half the keyboard.
    public static func frame(metrics: KeyMetrics, keyboardHeight: CGFloat, width: CGFloat) -> CGRect {
        let h = viewport(metrics: metrics, keyboardHeight: keyboardHeight)
        return CGRect(x: cardInset, y: metrics.strip, width: max(0, width * widthRatio), height: h)
    }

    /// One list row in the card. `index` is zero based. The height is `rowHeight`, including for the accessibility element.
    public static func rowFrame(index: Int, in list: CGRect, offset: CGFloat) -> CGRect {
        CGRect(
            x: list.minX,
            y: list.minY + CGFloat(index) * rowHeight - offset,
            width: list.width,
            height: rowHeight)
    }

    public var maxOffset: CGFloat {
        max(0, CGFloat(count) * Self.rowHeight - viewport)
    }

    public func clamped() -> SuggestionList {
        var next = self
        next.offset = min(max(0, offset), maxOffset)
        return next
    }

    /// `dy` is the finger's vertical travel since the last move. Down is positive, and the rows follow the finger.
    public func scrolled(by dy: CGFloat) -> SuggestionList {
        var next = self
        next.offset -= dy
        return next.clamped()
    }

    /// `y` is the distance from the top of the list. Nil outside the viewport, or past the last row.
    public func row(at y: CGFloat) -> Int? {
        guard count > 0, y >= 0, y < viewport else { return nil }
        let index = Int(floor((y + offset) / Self.rowHeight))
        guard index >= 0, index < count else { return nil }
        return index
    }
}

/// One finger on the open list. A lift picks the row at `y`. A vertical drag of `dragStart` scrolls instead.
/// `time` is seconds from an arbitrary zero. A hold of any length is still a pick.
public struct SuggestionTouch: Equatable {
    public let originY: CGFloat
    public let began: TimeInterval
    public private(set) var lastY: CGFloat
    public private(set) var scrolling = false

    public init(y: CGFloat, at time: TimeInterval = 0) {
        originY = y
        lastY = y
        began = time
    }

    /// The scroll delta once the finger has travelled far enough. Nil while the gesture is still a tap.
    public mutating func moved(to y: CGFloat) -> CGFloat? {
        if !scrolling, abs(y - originY) >= SuggestionList.dragStart {
            scrolling = true
        }
        guard scrolling else { return nil }
        let dy = y - lastY
        lastY = y
        guard dy != 0 else { return nil }
        return dy
    }

    /// The row to insert on lift. Nil after a drag, or when `y` is not on a row.
    public func lifted(at y: CGFloat, in list: SuggestionList, time: TimeInterval) -> Int? {
        guard !scrolling, time >= began else { return nil }
        return list.row(at: y)
    }
}

/// One piece of the suggestion bar, in display order.
/// `SuggestionBar.slots` is the order. A layout change edits that function.
public enum BarSlot: Equatable, Hashable {
    case englishToggle
    case khmerToggle
    /// The second Khmer candidate. Dropped when the bar is tight.
    case secondCandidate
    /// The top Khmer candidate. It stays at 17 pt and is not truncated.
    case topCandidate
    /// The typed Latin, in quotes. The middle truncates when the cell is short.
    case quotedInput
    case count
    case clipboard
    /// Idle help, left aligned, with 12 pt of padding on each side.
    case hint
    case paste
    /// Idle, with nothing in the middle.
    case resting
}

/// One cell of the typing bar. `width` is the cell, not including the rule after the chip.
public struct SlotFrame: Equatable {
    public var slot: BarSlot
    public var width: CGFloat

    public init(slot: BarSlot, width: CGFloat) {
        self.slot = slot
        self.width = width
    }
}

public enum SuggestionBar {
    /// Measured on the iOS 26 system keyboard (iPhone 16e). Each rule is 24 pt.
    public static let dividerLength: CGFloat = 24
    /// The count chip is at least this wide and 44 pt tall. The whole chip is the hit area.
    public static let chipMinWidth: CGFloat = 48
    public static let chipMinHeight: CGFloat = 44
    /// Space between a cell's text and the rule on each side.
    public static let cellPadding: CGFloat = 12
    /// Candidates stay this size. The quoted text truncates instead of the top candidate shrinking.
    public static let candidatePointSize: CGFloat = 17

    /// Idle, the typing order, or the open-list order.
    /// Pass `barWidth` while a word has candidates. The default width fits every typing cell.
    /// `listOpen` leaves only the chip and the quoted text. The candidates are in the card.
    public static func slots(typed: Bool, suggestionCount: Int, paste: Bool, hint: Bool, clipboard: Bool,
                             barWidth: CGFloat = 800, chip: CGFloat = 48, quoted: CGFloat = 40,
                             top: CGFloat = 40, second: CGFloat = 40, divider: CGFloat = 1,
                             listOpen: Bool = false) -> [BarSlot] {
        if typed && suggestionCount > 0 {
            if listOpen { return [.count, .quotedInput] }
            return typingFrames(barWidth: barWidth, chip: chip, quoted: quoted, top: top, second: second,
                                divider: divider, hasSecond: suggestionCount > 1).map(\.slot)
        }
        if typed { return [.quotedInput] }
        var out: [BarSlot] = [.englishToggle, .khmerToggle]
        if paste {
            out.append(.paste)
        } else if hint {
            out.append(.hint)
        } else {
            out.append(.resting)
        }
        if clipboard { out.append(.clipboard) }
        return out
    }

    /// Chip, then the quoted text, the top candidate, and the second candidate when the top fits its cell.
    /// The chip is never narrower than `chipMinWidth`. If the top text is wider than the padded third,
    /// at any bar width, the second cell drops. The top cell then keeps the full 17 pt text, and the
    /// quoted cell takes what is left, so the quote truncates before the top candidate does.
    public static func typingFrames(barWidth: CGFloat, chip: CGFloat, quoted: CGFloat, top: CGFloat,
                                    second: CGFloat, divider: CGFloat, hasSecond: Bool) -> [SlotFrame] {
        _ = quoted
        let chipW = max(chipMinWidth, chip)
        let third = textCell(barWidth: barWidth, chipW: chipW, divider: divider, textCount: 3)
        if hasSecond && second > 0 && top <= contentWidth(third) {
            let rest = max(0, barWidth - chipW - 3 * divider)
            return [
                SlotFrame(slot: .count, width: chipW),
                SlotFrame(slot: .quotedInput, width: third),
                SlotFrame(slot: .topCandidate, width: third),
                SlotFrame(slot: .secondCandidate, width: rest - third - third),
            ]
        }
        let rest = max(0, barWidth - chipW - 2 * divider)
        let topW = min(top + cellPadding * 2, rest)
        return [
            SlotFrame(slot: .count, width: chipW),
            SlotFrame(slot: .quotedInput, width: max(0, rest - topW)),
            SlotFrame(slot: .topCandidate, width: topW),
        ]
    }

    /// The open list leaves the chip and the quoted text. The candidates are in the card.
    public static func openFrames(barWidth: CGFloat, chip: CGFloat, divider: CGFloat) -> [SlotFrame] {
        let chipW = max(chipMinWidth, chip)
        return [
            SlotFrame(slot: .count, width: chipW),
            SlotFrame(slot: .quotedInput, width: max(0, barWidth - chipW - divider)),
        ]
    }

    /// The width a text cell gets when `textCount` cells share the bar after the chip.
    static func textCell(barWidth: CGFloat, chipW: CGFloat, divider: CGFloat, textCount: Int) -> CGFloat {
        let rest = max(0, barWidth - chipW - CGFloat(textCount) * divider)
        return rest / CGFloat(textCount)
    }

    /// The text width that fits in a cell after 12 pt of padding on each side.
    public static func contentWidth(_ cell: CGFloat) -> CGFloat {
        max(0, cell - cellPadding * 2)
    }

    /// A short rule sits between typing cells, including the chip and the quoted text.
    /// The idle bar has the same spacing and no rules.
    public static func showsDivider(between a: BarSlot, and b: BarSlot) -> Bool {
        a.isTyping && b.isTyping
    }
}

extension BarSlot {
    /// Count, quoted text, and candidates. Idle toggles, the hint, and the clipboard are not typing cells.
    var isTyping: Bool {
        switch self {
        case .count, .quotedInput, .topCandidate, .secondCandidate: return true
        case .englishToggle, .khmerToggle, .clipboard, .hint, .paste, .resting: return false
        }
    }
}
