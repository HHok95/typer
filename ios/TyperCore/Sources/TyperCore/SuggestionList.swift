import CoreGraphics
import Foundation

/// The numbered candidate list that opens from the count button and scrolls over the keys.
/// A short tap inserts the row under the finger. A vertical drag scrolls. The touch layer
/// keeps the space-bar trackpad, key long-press, and held delete for the same touch.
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
