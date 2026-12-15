import Foundation

/// The keyboard's link to the host app. The real one wraps UITextDocumentProxy.
public protocol TextProxy: AnyObject {
    /// Text before the caret, as the host reports it (may or may not include marked text; may be nil).
    var documentContextBeforeInput: String? { get }
    /// Replace the marked text with `text`. `selectedRange` is the selection inside it, in UTF-16.
    /// A zero length places the caret. "" clears the marked text.
    func setMarkedText(_ text: String, selectedRange: NSRange)
    /// Keep the marked text as plain text.
    func unmarkText()
    func insertText(_ text: String)
    func deleteBackward()
}

/// Where engine work runs. The Rust engine is not thread-safe: every engine call goes through `async`/`sync`,
/// which must be one serial queue. `main` hops back to the main thread. Tests inject `.immediate`.
public struct Scheduler {
    public var async: (@escaping () -> Void) -> Void
    public var sync: (() -> Void) -> Void
    public var main: (@escaping () -> Void) -> Void

    public init(async: @escaping (@escaping () -> Void) -> Void, sync: @escaping (() -> Void) -> Void,
                main: @escaping (@escaping () -> Void) -> Void) {
        self.async = async
        self.sync = sync
        self.main = main
    }

    public static let immediate = Scheduler(async: { $0() }, sync: { $0() }, main: { $0() })

    public static func background() -> Scheduler {
        let q = DispatchQueue(label: "typer.engine", qos: .userInteractive)
        return Scheduler(async: { q.async(execute: $0) }, sync: { q.sync(execute: $0) },
                         main: { DispatchQueue.main.async(execute: $0) })
    }
}

extension TextProxy {
    /// Mark `text` with the caret after the last character.
    public func setMarkedText(_ text: String) {
        setMarkedText(text, selectedRange: NSRange(location: (text as NSString).length, length: 0))
    }
}

/// What a space-bar trackpad move did to an open phrase.
public enum TrackpadMove: Equatable {
    /// Nothing is being composed. The keyboard moves the document caret.
    case document
    /// The caret moved, and it is still inside the phrase.
    case inside
    /// The phrase was committed as typed. The caret sits on the edge it crossed.
    /// `overflow` is how many clusters the drag still has to travel from there.
    case committed(overflow: Int)
}

/// How a field wants its keys. Everything but `.text` passes straight through, like English mode.
public enum FieldType { case text, email, number }

/// Sing Khmer typing rules from the macOS input method (macos/InputController.swift), adapted to touch.
/// Letters, `'`, spaces and ASCII punctuation build a Latin phrase shown as marked text; `suggestions`
/// are its Khmer conversions. Every event returns whether it consumed the key; if not, the keyboard
/// does its normal thing with it.
public final class Composer {
    private static var english = false  // shared by every keyboard instance while the process lives, like macOS

    public private(set) var suggestions: [String] = []
    /// The phrase as typed, for the candidate bar's Latin chip.
    public private(set) var typed = ""
    /// Character index in `typed` where the caret sits. `typed.count` is after the last letter.
    public private(set) var caret = 0
    public var isComposing: Bool { !typed.isEmpty }

    /// Sing layout: Latin keys, typed as Sing (Khmer mode) or as is (English mode). Khmer layout: Khmer letters,
    /// typed straight into the field.
    public enum Layout: String { case sing, khmer }
    /// The layout the user last picked; a field that forces Sing never overwrites it.
    public private(set) var chosen: Layout
    /// The layout in use: Sing in a secure, email or number field, else `chosen`.
    public var layout: Layout { layoutForced ? .sing : chosen }
    public var layoutForced: Bool { secure || field != .text }
    /// Whether the bar's rightmost slot switches layouts now; while a Phrase is open it keeps the Latin instead.
    public var canSwitchLayout: Bool { !isComposing && !layoutForced }

    /// "ខ" or "EN"; a secure, email or number field shows EN.
    public var mode: String { passthrough ? "EN" : "ខ" }

    /// Called on the main thread when new suggestions arrive after a key (they are computed off-thread).
    public var onSuggestions: (() -> Void)?

    private let engine: Suggester
    private let scheduler: Scheduler
    private var suggestionsFor = ""  // the Phrase `suggestions` were computed for
    private var requestSeq = 0  // main thread: bumped on every Phrase change
    private let latest = LockedInt()  // same value, readable from the engine queue to skip stale work
    private let proxy: TextProxy
    private let usesMarkedText: Bool
    private var secure = false
    private var field = FieldType.text
    private var anchor: String?  // marked text: the context before the caret when the phrase began
    private var shown = ""  // without marked text: the phrase as plain text in the document (ASCII)

    /// `usesMarkedText: false` is the fallback for hosts that mishandle marked text: the phrase is
    /// typed as plain text, and a commit deletes its length and inserts the choice.
    public init(engine: Suggester, proxy: TextProxy, usesMarkedText: Bool = true,
                scheduler: Scheduler = .background(), layout: Layout = .sing) {
        chosen = layout
        self.engine = engine
        self.scheduler = scheduler
        self.proxy = proxy
        self.usesMarkedText = usesMarkedText
    }

    private var passthrough: Bool {
        switch field {
        case .text: Self.english || secure
        case .email, .number: true
        }
    }

    /// Passthrough is on (EN, or a secure/email/number field). If it came on mid-phrase
    /// (EN toggled in another keyboard instance), keep the phrase as typed.
    private func passingThrough() -> Bool {
        guard passthrough else { return false }
        _ = keepLatin()
        return true
    }

    /// A typed character: letter, `'`, space, punctuation, digit, emoji, ...
    public func key(_ text: String) -> Bool {
        if layout == .khmer {  // no Phrase, no Marked text, no engine
            proxy.insertText(text)
            return true
        }
        if passingThrough() { return false }
        guard text.count == 1, let c = text.first else { return otherKey() }
        let starting = !isComposing
        if c.isASCII && (c.isLetter || c == "'" || c.isNumber) {  // a digit starts a Phrase too: 100 -> ១០០, មួយរយ
            insert(c)
        } else if c == " " && isComposing {
            // A tap adds a space to the phrase and never commits. At the end, a second space is ignored.
            if caret < typed.count || !typed.hasSuffix(" ") { insert(" ") }
        } else if isComposing && c.isASCII && (c.isPunctuation || c.isSymbol || c.isNumber) {
            insert(c)  // stays as typed in the suggestion: "knhom," -> ខ្ញុំ, and "mean 3 nak" -> មាន 3 នាក់
        } else {
            return otherKey()
        }
        if starting { anchor = proxy.documentContextBeforeInput }
        update()
        return true
    }

    /// Emoji, non-ASCII, ...: insert the top suggestion, then let the key through.
    private func otherKey() -> Bool {
        if isComposing { commit(0, learn: false) }
        return false
    }

    public func backspace() -> Bool {
        if layout == .khmer { return khmerBackspace() }
        guard !passingThrough(), isComposing else { return false }
        guard caret > 0 else { return true }
        typed.remove(at: typed.index(typed.startIndex, offsetBy: caret - 1))
        caret -= 1
        update()
        return true
    }

    /// Held delete, once it has sped up: drop the word before the caret, spaces after it included.
    public func deleteWord() -> Bool {
        if layout == .khmer { return false }
        guard !passingThrough(), isComposing else { return false }
        let n = WordChop.characters(in: String(typed.prefix(caret)))
        guard n > 0 else { return true }
        let end = typed.index(typed.startIndex, offsetBy: caret)
        typed.removeSubrange(typed.index(end, offsetBy: -n)..<end)
        caret -= n
        update()
        return true
    }

    /// Space-bar trackpad while a phrase is open. A horizontal move stays inside the marked text.
    /// Crossing either end, or moving to another line, commits the phrase as typed and reports
    /// the clusters still to travel in the document. Hosts without marked text commit at once.
    public func trackpad(dx: Int, lines: Int) -> TrackpadMove {
        guard isComposing, !passingThrough() else { return .document }
        let next = caret + dx
        if usesMarkedText, lines == 0, (0...typed.count).contains(next) {
            if next != caret {
                caret = next
                placeCaret()
            }
            return .inside
        }
        let length = typed.count
        let edge = usesMarkedText ? min(max(next, 0), length) : length
        let overflow = next - edge
        if usesMarkedText {
            caret = edge
            placeCaret()
            proxy.unmarkText()
        }
        reset()
        return .committed(overflow: overflow)
    }

    /// Khmer layout: one backspace removes one Unicode scalar, even inside a stacked cluster. Hosts differ on
    /// what deleteBackward removes (cluster or scalar), so re-read the context and restore only what's missing.
    private func khmerBackspace() -> Bool {
        guard let ctx = proxy.documentContextBeforeInput, let cluster = ctx.last,
            cluster.unicodeScalars.count > 1  // one scalar (or no context): plain deleteBackward
        else { return false }
        let keep = String(String.UnicodeScalarView(cluster.unicodeScalars.dropLast()))
        let want = ctx.unicodeScalars.count - 1
        proxy.deleteBackward()
        let now = (proxy.documentContextBeforeInput ?? "").unicodeScalars.count
        if want > now { proxy.insertText(String(String.UnicodeScalarView(keep.unicodeScalars.suffix(want - now)))) }
        return true
    }

    public func returnKey() -> Bool { commitTop() }

    /// Commit the top Suggestion, learn nothing (only a tap is a Pick). False when there's nothing to commit.
    public func commitTop() -> Bool {
        guard !passingThrough(), isComposing else { return false }
        commit(0, learn: false)
        return true
    }

    public func candidateTapped(_ index: Int) -> Bool {
        guard !passingThrough(), isComposing else { return false }
        commit(index)
        return true
    }

    /// The Latin chip: insert the phrase exactly as typed, learn nothing.
    public func rawLatin() -> Bool {
        guard !passingThrough(), isComposing else { return false }
        _ = write(typed, final: true)
        return true
    }

    /// Whether the ខ/EN key does anything right now; the keyboard dims it otherwise.
    public var canToggle: Bool { !isComposing && !secure && field == .text }

    /// Khmer <-> English. Ignored mid-phrase (a stray tap) and in fields that are English anyway.
    public func toggleMode() -> Bool {
        guard canToggle else { return false }
        Self.english.toggle()
        return true
    }

    /// Sing <-> Khmer layout. Refused while a Phrase is open.
    public func switchLayout() -> Bool {
        guard canSwitchLayout else { return false }
        chosen = chosen == .sing ? .khmer : .sing
        return true
    }

    /// textDidChange / selectionDidChange, including the echoes of the Composer's own writes.
    /// Mid-phrase, if the caret has left the phrase, keep the phrase as typed.
    public func textChanged() -> Bool {
        guard isComposing, !stillAfterPhrase() else { return false }
        return keepLatin()
    }

    /// Whether the text before the caret is still inside the phrase. A nil context counts as yes:
    /// some hosts never report it, and a false "moved" would end every phrase after one letter.
    /// A caret in the middle counts only when the text before it is the prefix this Composer placed.
    /// Any other prefix means the host moved the caret.
    private func stillAfterPhrase() -> Bool {
        guard let before = proxy.documentContextBeforeInput else { return true }
        if !usesMarkedText { return before.hasSuffix(shown) }
        if before.hasSuffix(typed) || before == anchor { return true }  // iOS may or may not count marked text
        let inside: String
        if let anchor {
            guard before.hasPrefix(anchor) else { return false }
            inside = String(before.dropFirst(anchor.count))
        } else {
            inside = before
        }
        return inside == String(typed.prefix(caret))
    }

    /// Focus left the field or the keyboard was dismissed: keep the phrase as typed.
    public func fieldEnded() -> Bool { keepLatin() }

    /// A new field, or its traits changed (iOS re-reports unchanged traits; those are ignored).
    public func fieldTraitsChanged(secure: Bool, type: FieldType) -> Bool {
        guard secure != self.secure || type != field else { return false }
        let kept = keepLatin()
        self.secure = secure
        field = type
        return kept
    }

    /// Marked text updates now; suggestions follow from the engine queue, the latest request wins.
    /// Until they land, the previous ones stay on the bar.
    private func update() {
        invalidate()
        if !typed.isEmpty {
            let input = typed, seq = requestSeq, latest = latest, engine = engine, scheduler = scheduler
            scheduler.async { [weak self] in
                guard latest.value == seq else { return }  // a newer key already superseded this one
                let result = engine.suggest(input, 9)
                scheduler.main {
                    guard let self, self.requestSeq == seq else { return }
                    self.suggestions = result
                    self.suggestionsFor = input
                    self.onSuggestions?()
                }
            }
        }
        _ = write(typed, final: typed.isEmpty)
    }

    private func invalidate() {
        requestSeq += 1
        latest.value = requestSeq
    }

    /// A Pick must come from the current Phrase: if its result hasn't landed, compute it now.
    private func commit(_ index: Int, learn: Bool = true) {
        let input = typed
        if suggestionsFor != input {
            scheduler.sync { suggestions = engine.suggest(input, 9) }
            suggestionsFor = input
        }
        guard suggestions.indices.contains(index) else {
            _ = write(input, final: true)
            return
        }
        if write(suggestions[index], final: true), learn {
            let engine = engine
            scheduler.async { engine.pick(input, index) }
        }
    }

    /// Leave the phrase in the document as it stands (Latin), no learning.
    private func keepLatin() -> Bool {
        guard isComposing else { return false }
        if usesMarkedText { proxy.unmarkText() }
        reset()
        return true
    }

    private func insert(_ c: Character) {
        let at = typed.index(typed.startIndex, offsetBy: min(caret, typed.count))
        typed.insert(c, at: at)
        caret += 1
    }

    /// UTF-16 index of character `n`. A Sing phrase is ASCII, so this is `n`.
    private func utf16Offset(in text: String, characters n: Int) -> Int {
        let n = min(max(n, 0), text.count)
        if n == text.count { return (text as NSString).length }
        let i = text.index(text.startIndex, offsetBy: n)
        let u = i.samePosition(in: text.utf16) ?? text.utf16.endIndex
        return text.utf16.distance(from: text.utf16.startIndex, to: u)
    }

    private func placeCaret() {
        let end = (typed as NSString).length
        let loc = min(utf16Offset(in: typed, characters: caret), end)
        proxy.setMarkedText(typed, selectedRange: NSRange(location: loc, length: 0))
    }

    /// Show `text` as the phrase; `final` ends the phrase with `text` in the document.
    /// False if the fallback found the caret moved and kept the Latin instead.
    private func write(_ text: String, final: Bool) -> Bool {
        if usesMarkedText {
            let end = (text as NSString).length
            // A commit replaces the phrase, so the caret goes after that text, not at the Latin index.
            let loc = final ? end : min(utf16Offset(in: text, characters: caret), end)
            proxy.setMarkedText(text, selectedRange: NSRange(location: loc, length: 0))
        } else {
            let same = zip(shown, text).prefix { $0 == $1 }.count
            let deletes = shown.count - same  // shown is ASCII: one deleteBackward per character
            if deletes > 0 && proxy.documentContextBeforeInput?.hasSuffix(shown) != true {
                _ = keepLatin()  // don't delete blind: that could eat the user's text
                return false
            }
            for _ in 0..<deletes { proxy.deleteBackward() }
            let rest = text.dropFirst(same)
            if !rest.isEmpty { proxy.insertText(String(rest)) }
            shown = text
        }
        if final {
            if usesMarkedText { proxy.unmarkText() }
            reset()
        }
        return true
    }

    private func reset() {
        typed = ""
        caret = 0
        shown = ""
        anchor = nil
        suggestions = []
        suggestionsFor = ""
        invalidate()
    }
}

private final class LockedInt {
    private let lock = NSLock()
    private var v = 0
    var value: Int {
        get { lock.lock(); defer { lock.unlock() }; return v }
        set { lock.lock(); v = newValue; lock.unlock() }
    }
}
