import UIKit

/// The one UIKit view that takes every touch on the keys. SwiftUI per-key gestures drop or delay fast, overlapping
/// touches in a keyboard extension, and the gaps between keys hit nothing; here every touch resolves to the nearest key
/// (KeyLayout.hit) and KeyTouches decides what fires. Touches outside the key area fall through to the SwiftUI bar and panel.
/// Holding a key with a long-press list 0.3 s opens its LongPressPanel; that touch then picks an option instead.
final class TouchLayer: UIView {
    var keys: (CGFloat) -> [Key] = { _ in [] }
    var press: () -> Void = {}
    var fire: (KeyAction) -> Void = { _ in }
    var pressedChanged: ([Key]) -> Void = { _ in }
    var panelChanged: (LongPressPanel?, Int) -> Void = { _, _ in }
    var cursorModeStarted: () -> Void = {}
    var cursorModeEnded: () -> Void = {}
    var canTrackpad: () -> Bool = { false }  // the controller turns this on; a phrase does not block it
    var moveCursor: (_ clusters: Int, _ lines: Int) -> Void = { _, _ in }
    /// Held delete, once it has sped up from characters to words.
    var wordDelete: () -> Void = {}
    /// Globe held long enough to show the system's keyboard list.
    var globeHold: (UIView, UIEvent?) -> Void = { _, _ in }
    /// The open candidate list, in this view's coordinates. Nil keeps every touch on the keys.
    var suggestionFrame: () -> CGRect? = { nil }
    var suggestionList: () -> SuggestionList = { SuggestionList(count: 0, offset: 0, viewport: 0) }
    /// The words in the open list, in row order. UI tests read them from the row labels.
    var suggestionWords: () -> [String] = { [] }
    /// Space-bar name. Khmer tips use ដកឃ្លា.
    var spaceLabel: () -> String = { "space" }
    /// Finger travel while the list is open. Down is positive.
    var scrollSuggestions: (CGFloat) -> Void = { _ in }
    var pickSuggestion: (Int) -> Void = { _ in }
    /// A tap outside the open card. Closes the list and does not type.
    var dismissSuggestions: () -> Void = {}

    private var tracker = KeyTouches<ObjectIdentifier>()
    private var repeater: Task<Void, Never>?
    private var hold: (id: ObjectIdentifier, timer: DispatchWorkItem)?
    private var pad: (id: ObjectIdentifier, pad: Trackpad, time: TimeInterval)?  // the space touch that became the trackpad
    private var panel: (id: ObjectIdentifier, panel: LongPressPanel, selected: Int)?
    private var lastEvent: UIEvent?
    /// A touch that landed on the open candidate list. It never starts a key hold.
    private var listDrag: (id: ObjectIdentifier, touch: SuggestionTouch)?

    /// Sits on the key band only, so it does not cover the suggestion bar. The drawn keys do not accept hits,
    /// and iOS then leaves them out of the accessibility tree. These elements are what UI tests tap.
    private let access = KeyBandAccess()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isExclusiveTouch = false
        // Not .clear: since iOS 26 the host app decides where keyboard touches go from our layer tree, and a fully
        // clear view counts as see-through, so no touch reached the keyboard at all. An invisible tint makes it solid.
        backgroundColor = UIColor(white: 0.5, alpha: 0.015)
        access.refresh = { [weak self] in self?.accessElements() ?? [] }
        addSubview(access)
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { repeater?.cancel(); hold?.timer.cancel() }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard bounds.contains(point) else { return false }
        if suggestionFrame() != nil { return true }  // the open card eats the bar and the keys, so an outside tap cannot type
        let rects = keys(bounds.width).map(\.rect)
        guard let top = rects.map(\.minY).min(), let bottom = rects.map(\.maxY).max() else { return false }
        return point.y >= top - 3 && point.y <= bottom + 4  // not below the strip while the Clipboard panel is open
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        access.frame = accessBand()
    }

    /// This view sits over the keys and takes their touches. A hit in the suggestion bar falls through.
    /// iOS 18 and later call this method. The one-argument form is gone from the iOS 27 SDK.
    /// Nil tells the search to keep looking, so the bar stays visible. The keys are on `access`.
    @available(iOS 18.0, *)
    override func accessibilityHitTest(_ point: CGPoint, event: UIEvent?) -> Any? { nil }

    /// The key band, or the open candidate list, both of which start under the suggestion bar.
    private func accessBand() -> CGRect {
        if let list = suggestionFrame(), list.height > 1 { return list }
        let rects = keys(bounds.width).map(\.rect).filter { $0.width > 1 && $0.height > 1 }
        guard let top = rects.map(\.minY).min(), let bottom = rects.map(\.maxY).max(), bottom > top else { return .zero }
        return CGRect(x: 0, y: top, width: bounds.width, height: bottom - top)
    }

    /// Keys and open list rows, in this view's coordinates. The page host turns these into accessibility
    /// elements XCUITest can see. The extension keeps using `access` instead.
    func pageAccessItems() -> [(identifier: String, label: String, frame: CGRect)] {
        if let list = suggestionFrame(), list.height > 1 {
            let words = suggestionWords()
            if !words.isEmpty { return rowItems(words, in: list) }
        }
        return keyItems()
    }

    /// The key the page host should fire for an accessibility id. Nil for the suggestion bar.
    func action(for identifier: String) -> KeyAction? {
        keys(bounds.width).first { keyIdentifier($0) == identifier }?.action
    }

    func frame(for identifier: String) -> CGRect? {
        keys(bounds.width).first { keyIdentifier($0) == identifier }?.rect
    }

    private func keyItems() -> [(identifier: String, label: String, frame: CGRect)] {
        keys(bounds.width).compactMap { key in
            guard key.rect.width > 1, key.rect.height > 1 else { return nil }
            let label = keyLabel(key)
            let identifier = keyIdentifier(key)
            guard !label.isEmpty, !identifier.isEmpty else { return nil }
            return (identifier: identifier, label: label, frame: key.rect)
        }
    }

    private func rowItems(_ words: [String], in list: CGRect) -> [(identifier: String, label: String, frame: CGRect)] {
        let offset = suggestionList().offset
        return words.enumerated().compactMap { index, word in
            let row = SuggestionList.rowFrame(index: index, in: list, offset: offset)
            guard row.intersects(list) else { return nil }
            let number = index + 1
            return (identifier: "suggestion-row-\(number)", label: "\(number), \(word)", frame: row)
        }
    }

    private func accessElements() -> [UIAccessibilityElement] {
        if let list = suggestionFrame(), list.height > 1 {
            let words = suggestionWords()
            if !words.isEmpty { return rowElements(words, in: list) }
        }
        return keyElements()
    }

    private func keyElements() -> [UIAccessibilityElement] {
        keys(bounds.width).compactMap { key in
            guard key.rect.width > 1, key.rect.height > 1 else { return nil }
            let label = keyLabel(key)
            guard !label.isEmpty else { return nil }
            let element = UIAccessibilityElement(accessibilityContainer: access)
            element.accessibilityIdentifier = keyIdentifier(key)
            element.accessibilityLabel = label
            element.accessibilityTraits = .button
            let local = key.rect.offsetBy(dx: -access.frame.minX, dy: -access.frame.minY)
            element.accessibilityFrameInContainerSpace = local
            element.accessibilityFrame = UIAccessibility.convertToScreenCoordinates(local, in: access)
            return element
        }
    }

    private func rowElements(_ words: [String], in list: CGRect) -> [UIAccessibilityElement] {
        let offset = suggestionList().offset
        return words.enumerated().compactMap { index, word in
            let row = SuggestionList.rowFrame(index: index, in: list, offset: offset)
            guard row.intersects(list) else { return nil }
            let number = index + 1
            let element = UIAccessibilityElement(accessibilityContainer: access)
            element.accessibilityIdentifier = "suggestion-row-\(number)"
            element.accessibilityLabel = "\(number), \(word)"
            element.accessibilityTraits = .button
            let local = row.offsetBy(dx: -access.frame.minX, dy: -access.frame.minY)
            element.accessibilityFrameInContainerSpace = local
            element.accessibilityFrame = UIAccessibility.convertToScreenCoordinates(local, in: access)
            return element
        }
    }

    /// Stable names. The system keyboard uses the same labels (shift, delete), so the test matches these instead.
    private func keyIdentifier(_ key: Key) -> String {
        switch key.action {
        case .char(let c): return "key-\(c.lowercased())"
        case .shift: return "key-shift"
        case .backspace: return "key-delete"
        case .space: return "key-space"
        case .returnKey: return "key-return"
        case .globe: return "key-globe"
        case .dismiss: return "key-dismiss"
        case .symbols, .page: return ""
        }
    }

    private func keyLabel(_ key: Key) -> String {
        switch key.action {
        case .char(let c): return c
        case .shift: return "shift"
        case .backspace: return "delete"
        case .globe: return "Next keyboard"
        case .space: return spaceLabel()
        case .returnKey: return "return"
        case .dismiss: return "Hide keyboard"
        case .symbols, .page: return ""
        }
    }

    /// The drawn keys are not in the accessibility tree. This view publishes them, and the list rows when that list is open.
    /// Touches pass through to the touch layer, which still decides what a tap does.
    private final class KeyBandAccess: UIView {
        var refresh: (() -> [UIAccessibilityElement])?
        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { false }
        override var accessibilityElements: [Any]? {
            get { refresh?() }
            set {}
        }
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow == nil { reset() }
    }

    private func key(_ t: UITouch) -> Key? { KeyLayout.hit(t.location(in: self), in: keys(bounds.width)) }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        lastEvent = event
        for t in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            if pad != nil { continue }  // the trackpad owns the keyboard until its finger lifts
            let at = t.location(in: self)
            if let frame = suggestionFrame() {
                if frame.contains(at) {
                    // Inside the card: scroll or pick. The finger does not hold the key underneath.
                    closePanel(typing: false)
                    hold?.timer.cancel(); hold = nil
                    listDrag = (ObjectIdentifier(t), SuggestionTouch(y: at.y - frame.minY, at: t.timestamp))
                } else {
                    closePanel(typing: false)
                    hold?.timer.cancel(); hold = nil
                    listDrag = nil
                    dismissSuggestions()
                }
                continue
            }
            closePanel(typing: true)  // like rollover: a new touch finishes the open panel
            hold?.timer.cancel(); hold = nil
            listDrag = nil
            guard let k = key(t) else { continue }
            run(tracker.down(ObjectIdentifier(t), k))
            if !k.longPress.isEmpty || k.action == .space && canTrackpad() || k.action == .globe { startHold(t, k) }
        }
        pressedChanged(tracker.pressed)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let id = ObjectIdentifier(t)
            if let p = panel, p.id == id {
                let i = p.panel.index(at: t.location(in: self).x)
                if i != p.selected { panel?.selected = i; panelChanged(p.panel, i) }
            } else if var d = pad, d.id == id {
                let m = d.pad.move(to: t.location(in: self), dt: t.timestamp - d.time)
                pad = (d.id, d.pad, t.timestamp)
                if m.dx != 0 || m.dy != 0 { moveCursor(m.dx, m.dy) }
            } else if var drag = listDrag, drag.id == id {
                guard let frame = suggestionFrame() else { listDrag = nil; continue }
                let y = t.location(in: self).y - frame.minY
                if let dy = drag.touch.moved(to: y) { scrollSuggestions(dy) }
                listDrag = drag
            } else if let k = key(t) { run(tracker.move(id, k)) }
        }
        pressedChanged(tracker.pressed)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            let id = ObjectIdentifier(t)
            endHold(t); if pad?.id == id { endPad(); continue }
            if panel?.id == id { closePanel(typing: true) }
            else if let drag = listDrag, drag.id == id {
                listDrag = nil
                if let frame = suggestionFrame() {
                    let y = t.location(in: self).y - frame.minY
                    if let row = drag.touch.lifted(at: y, in: suggestionList(), time: t.timestamp) {
                        pickSuggestion(row)
                    }
                }
            } else if let k = key(t) { run(tracker.up(id, k)) } else { run(tracker.cancel(id)) }
        }
        pressedChanged(tracker.pressed)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let id = ObjectIdentifier(t)
            endHold(t); if pad?.id == id { endPad() }
            if panel?.id == id { closePanel(typing: false) }
            if listDrag?.id == id { listDrag = nil }
            run(tracker.cancel(id))
        }
        pressedChanged(tracker.pressed)
    }

    private func reset() {
        repeater?.cancel()
        hold?.timer.cancel(); hold = nil; endPad(); lastEvent = nil
        listDrag = nil
        tracker = KeyTouches()
        closePanel(typing: false)
        pressedChanged([])
    }

    /// Opens the panel if the finger is still on or near `key` after 0.3 s (a wobble onto the neighbour's edge
    /// doesn't count as leaving); the tracker lets go of the touch, so the key fires nothing itself.
    private func startHold(_ t: UITouch, _ key: Key) {
        let id = ObjectIdentifier(t)
        let timer = DispatchWorkItem { [weak self, weak t] in
            guard let self, let t, hold?.id == id,
                  key.rect.insetBy(dx: -12, dy: -12).contains(t.location(in: self)) else { return }
            hold = nil
            if key.action == .globe {
                _ = tracker.cancel(id)
                pressedChanged(tracker.pressed)
                globeHold(self, lastEvent)
                return
            }
            if key.action == .space {
                guard canTrackpad() else { return }
                pad = (id, Trackpad(at: t.location(in: self)), t.timestamp)
                _ = tracker.cancel(id)  // release inserts no space
                cursorModeStarted()
                pressedChanged(tracker.pressed)
                return
            }
            _ = tracker.cancel(id)
            let p = LongPressPanel(key: key, width: bounds.width)
            panel = (id, p, 0)
            press()  // haptic: the panel is open
            pressedChanged(tracker.pressed)
            panelChanged(p, 0)
        }
        hold = (id, timer)
        let delay: TimeInterval = key.action == .space ? Trackpad.holdTime : key.action == .globe ? 0.5 : 0.3
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: timer)
    }

    private func endPad() {
        guard pad != nil else { return }
        pad = nil
        cursorModeEnded()
    }

    private func endHold(_ t: UITouch) {
        if hold?.id == ObjectIdentifier(t) { hold?.timer.cancel(); hold = nil }
    }

    private func closePanel(typing: Bool) {
        guard let p = panel else { return }
        panel = nil
        panelChanged(nil, 0)
        if typing { fire(.char(p.panel.options[p.selected])) }
    }

    private func run(_ effects: [KeyEffect]) {
        for e in effects {
            switch e {
            case .press: press()
            case .fire(let a): fire(a)
            case .startRepeat:
                repeater = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: DeletePace.initialDelay)
                    var tick = 0
                    while !Task.isCancelled {
                        let pace = DeletePace.pace(tick: tick)
                        if pace.deletesWord { self?.wordDelete() } else { self?.fire(.backspace) }
                        try? await Task.sleep(nanoseconds: pace.nanoseconds)
                        tick += 1
                    }
                }
            case .stopRepeat: repeater?.cancel()
            }
        }
    }
}
