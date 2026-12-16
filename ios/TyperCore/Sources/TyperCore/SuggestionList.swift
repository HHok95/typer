import CoreGraphics
import Foundation

/// The numbered candidate list that opens from the count button and scrolls over the keys.
/// A touch inside the list belongs to the list. A lift inserts the row. A vertical drag scrolls.
/// How long the finger stays down does not matter, so a slow tap does not open the key underneath.
public struct SuggestionList: Equatable {
    public static let rowHeight: CGFloat = 48
    /// Travel below this stays a tap. At this distance the finger is scrolling.
    public static let dragStart: CGFloat = 12

    public var count: Int
    public var offset: CGFloat
    public var viewport: CGFloat

    public init(count: Int, offset: CGFloat, viewport: CGFloat) {
        self.count = count
        self.offset = offset
        self.viewport = viewport
    }

    /// From just under the suggestion bar to the bottom of the keyboard.
    public static func viewport(metrics: KeyMetrics, keyboardHeight: CGFloat) -> CGFloat {
        max(0, keyboardHeight - metrics.strip)
    }

    public static func frame(metrics: KeyMetrics, keyboardHeight: CGFloat, width: CGFloat) -> CGRect {
        CGRect(x: 0, y: metrics.strip, width: width, height: viewport(metrics: metrics, keyboardHeight: keyboardHeight))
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
