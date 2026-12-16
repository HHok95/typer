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
    /// Finger travel while the list is open. Down is positive.
    var scrollSuggestions: (CGFloat) -> Void = { _ in }
    var pickSuggestion: (Int) -> Void = { _ in }

    private var tracker = KeyTouches<ObjectIdentifier>()
    private var repeater: Task<Void, Never>?
    private var hold: (id: ObjectIdentifier, timer: DispatchWorkItem)?
    private var pad: (id: ObjectIdentifier, pad: Trackpad, time: TimeInterval)?  // the space touch that became the trackpad
    private var panel: (id: ObjectIdentifier, panel: LongPressPanel, selected: Int)?
    private var lastEvent: UIEvent?
    /// A touch that landed on the open candidate list. It never starts a key hold.
    private var listDrag: (id: ObjectIdentifier, touch: SuggestionTouch)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isExclusiveTouch = false
        // Not .clear: since iOS 26 the host app decides where keyboard touches go from our layer tree, and a fully
        // clear view counts as see-through, so no touch reached the keyboard at all. An invisible tint makes it solid.
        backgroundColor = UIColor(white: 0.5, alpha: 0.015)
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { repeater?.cancel(); hold?.timer.cancel() }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let rects = keys(bounds.width).map(\.rect)
        guard bounds.contains(point), let top = rects.map(\.minY).min(), let bottom = rects.map(\.maxY).max() else { return false }
        return point.y >= top - 3 && point.y <= bottom + 4  // not below the strip while the Clipboard panel is open
    }

    /// This view sits over the keys and takes their touches. Accessibility and UI tests still see the SwiftUI
    /// keys and the suggestion list underneath. Touch delivery stays on `point(inside:)`.
    /// iOS 18 and later call this method. The one-argument form is gone from the iOS 27 SDK.
    /// Nil tells the search to keep looking, so the keys and the suggestion list stay visible.
    @available(iOS 18.0, *)
    override func accessibilityHitTest(_ point: CGPoint, event: UIEvent?) -> Any? { nil }

    override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow == nil { reset() }
    }

    private func key(_ t: UITouch) -> Key? { KeyLayout.hit(t.location(in: self), in: keys(bounds.width)) }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        lastEvent = event
        for t in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
            if pad != nil { continue }  // the trackpad owns the keyboard until its finger lifts
            let at = t.location(in: self)
            if let frame = suggestionFrame(), frame.contains(at) {
                // The list covers the keys. This finger scrolls or picks a row, and does not hold the key underneath.
                closePanel(typing: false)
                hold?.timer.cancel(); hold = nil
                listDrag = (ObjectIdentifier(t), SuggestionTouch(y: at.y - frame.minY, at: t.timestamp))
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
