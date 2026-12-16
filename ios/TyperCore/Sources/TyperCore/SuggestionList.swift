import CoreGraphics
import Foundation

/// The numbered candidate card that opens from the count chip. About four rows show, and the rest scroll.
/// A touch inside the list belongs to the list. A lift inserts the row. A vertical drag scrolls.
/// How long the finger stays down does not matter, so a slow tap does not open the key underneath.
public struct SuggestionList: Equatable {
    public static let rowHeight: CGFloat = 48
    /// Travel below this stays a tap. At this distance the finger is scrolling.
    public static let dragStart: CGFloat = 12
    /// Rows on screen before the card scrolls. Nine candidates still scroll.
    public static let visibleRows = 4
    /// The card hangs just inside the left edge, under the count chip.
    public static let cardInset: CGFloat = 6
    /// About half the keyboard. The rest of the keys stay visible beside it.
    public static let widthRatio: CGFloat = 0.5
    public static let cornerRadius: CGFloat = 14

    public var count: Int
    public var offset: CGFloat
    public var viewport: CGFloat

    public init(count: Int, offset: CGFloat, viewport: CGFloat) {
        self.count = count
        self.offset = offset
        self.viewport = viewport
    }

    /// Four rows, or less when the keyboard is shorter than that.
    public static func viewport(metrics: KeyMetrics, keyboardHeight: CGFloat) -> CGFloat {
        let room = max(0, keyboardHeight - metrics.strip - cardInset)
        return min(CGFloat(visibleRows) * rowHeight, room)
    }

    /// A card under the count chip. `x` is the left edge. The width is about half the keyboard.
    public static func frame(metrics: KeyMetrics, keyboardHeight: CGFloat, width: CGFloat) -> CGRect {
        let h = viewport(metrics: metrics, keyboardHeight: keyboardHeight)
        return CGRect(x: cardInset, y: metrics.strip, width: max(0, width * widthRatio), height: h)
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
    /// The top Khmer candidate. It sits in the middle cell and is not truncated.
    case topCandidate
    /// The typed Latin, in quotes. The middle truncates when the cell is short.
    case quotedInput
    case count
    case clipboard
    /// Idle help, left aligned. No rules beside it.
    case hint
    case paste
    /// Idle, with nothing in the middle. No rules.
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
    /// Measured on the iOS 26 system keyboard (iPhone 16e). The rule after the chip is 24 pt.
    public static let dividerLength: CGFloat = 24
    /// The count chip is at least this wide, and it is the full height of the bar.
    public static let chipMinWidth: CGFloat = 48
    /// At this width and below, a wide top candidate hides the second cell.
    public static let narrowPhone: CGFloat = 375
    /// On a narrow phone, a top candidate wider than this hides the second cell.
    public static let narrowTop: CGFloat = 90
    /// After the second cell is gone, the top candidate may use this share of the leftover width.
    public static let topShare: CGFloat = 0.6

    /// Idle, or the typing order for the given measurements.
    /// Pass `barWidth` while a word has candidates. The default width fits every typing cell.
    public static func slots(typed: Bool, suggestionCount: Int, paste: Bool, hint: Bool, clipboard: Bool,
                             barWidth: CGFloat = 800, chip: CGFloat = 48, quoted: CGFloat = 40,
                             top: CGFloat = 40, second: CGFloat = 40, divider: CGFloat = 1) -> [BarSlot] {
        if typed && suggestionCount > 0 {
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

    /// Chip, then the quoted text, the top candidate, and the second candidate when it fits.
    /// The chip is never narrower than `chipMinWidth`. The top candidate is never given less than its text
    /// until it reaches `topShare` of the width after the chip.
    public static func typingFrames(barWidth: CGFloat, chip: CGFloat, quoted: CGFloat, top: CGFloat,
                                    second: CGFloat, divider: CGFloat, hasSecond: Bool) -> [SlotFrame] {
        let chipW = max(chipMinWidth, chip)
        let rest = max(0, barWidth - chipW - divider)
        let third = rest / 3
        let roomy = hasSecond && second > 0 && quoted <= third && top <= third && second <= third
        let narrow = barWidth <= narrowPhone && top > narrowTop
        if roomy && !narrow {
            let cell = third
            return [
                SlotFrame(slot: .count, width: chipW),
                SlotFrame(slot: .quotedInput, width: cell),
                SlotFrame(slot: .topCandidate, width: cell),
                SlotFrame(slot: .secondCandidate, width: rest - cell - cell),
            ]
        }
        let half = rest / 2
        let topW = top <= half ? half : min(top, rest * topShare)
        return [
            SlotFrame(slot: .count, width: chipW),
            SlotFrame(slot: .quotedInput, width: max(0, rest - topW)),
            SlotFrame(slot: .topCandidate, width: topW),
        ]
    }

    /// The one rule in the bar. It follows the count chip.
    public static func showsDivider(between a: BarSlot, and b: BarSlot) -> Bool {
        a == .count && b == .quotedInput
    }
}
