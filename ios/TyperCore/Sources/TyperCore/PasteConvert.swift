import Foundation

/// A Latin paste the engine can render in Khmer, and that rendering.
/// The field keeps `pasted` until the user taps Convert.
public struct PasteOffer: Equatable {
    public let pasted: String
    public let converted: String
    /// The Khmer on one line, for the pill. The view truncates it when the bar is short.
    public var preview: String {
        converted.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    public init(pasted: String, converted: String) {
        self.pasted = pasted
        self.converted = converted
    }
}

/// Latin pasted into the field: what counts as a paste, how it becomes Khmer, and the guard before a replace.
/// Typing behaviour stays in the Composer. This only reads the engine's top Suggestion.
public enum LatinPaste {
    /// Longer than this and the pill stays hidden: `suggest` runs on the key path, and a pasted page would stall it.
    public static let maxPaste = 1_000

    /// Multi-character ASCII that contains a letter. One character is a key, not a paste.
    /// Any Khmer or other non-ASCII scalar rejects the whole paste.
    public static func isConvertible(_ text: String) -> Bool {
        guard text.count > 1, text.count <= maxPaste else { return false }
        var letter = false
        for scalar in text.unicodeScalars {
            guard scalar.isASCII else { return false }
            if scalar.value < 32 && scalar != "\n" && scalar != "\r" && scalar != "\t" { return false }
            if (65...90).contains(scalar.value) || (97...122).contains(scalar.value) { letter = true }
        }
        return letter
    }

    public static func containsKhmer(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x1780...0x17FF).contains($0.value) }
    }

    /// Characters added at the caret when `current` is `previous` plus that text.
    /// Nil when the caret moved, text was deleted, or the context was replaced.
    public static func inserted(previous: String, current: String) -> String? {
        guard current.count > previous.count, current.hasPrefix(previous) else { return nil }
        return String(current.dropFirst(previous.count))
    }

    /// Top Suggestion of each line. Line breaks stay, and so do the spaces at each end of a line.
    /// Inside a line the engine's own spacing applies: Khmer words join, Latin and punctuation keep their spaces.
    /// An empty Suggestion leaves that line as pasted.
    public static func convert(_ text: String, suggest: (String) -> [String]) -> String {
        var out = ""
        var line = ""
        func flush() {
            out += convertLine(line, suggest: suggest)
            line = ""
        }
        // Walk scalars so CR and LF each stay a break. Swift treats "\r\n" as one Character.
        for scalar in text.unicodeScalars {
            if scalar == "\n" || scalar == "\r" {
                flush()
                out.unicodeScalars.append(scalar)
            } else {
                line.unicodeScalars.append(scalar)
            }
        }
        flush()
        return out
    }

    /// How to replace `pasted` once `before` still ends with it. Nil means the caret moved: delete nothing.
    /// `deleteCount` is one `deleteBackward` per Character. A convertible paste is ASCII, so that is one grapheme each.
    public struct Replacement: Equatable {
        public let deleteCount: Int
        public let insert: String
    }

    public static func replacement(before: String?, pasted: String, converted: String) -> Replacement? {
        guard !pasted.isEmpty, let before, before.hasSuffix(pasted) else { return nil }
        return Replacement(deleteCount: pasted.count, insert: converted)
    }

    private static func convertLine(_ line: String, suggest: (String) -> [String]) -> String {
        guard let start = line.firstIndex(where: { !$0.isWhitespace }),
              let end = line.lastIndex(where: { !$0.isWhitespace }) else { return line }
        let core = String(line[start...end])
        let body = suggest(core).first.flatMap { $0.isEmpty ? nil : $0 } ?? core
        return String(line[..<start]) + body + String(line[line.index(after: end)...])
    }
}

/// Watches the host field for a Latin paste and holds the Convert offer until the user taps it or moves on.
/// `after` nil is read as "": iOS reports that at the end of a field. A caret move keeps `before + after` and is not a paste.
public struct PasteWatch {
    private struct Snapshot: Equatable {
        var before: String
        var after: String
        var document: UUID?
    }

    private var previous: Snapshot?
    private var ownDepth = 0
    public private(set) var offer: PasteOffer?

    public init() {}

    public mutating func dismiss() { offer = nil }

    /// The keyboard is about to change the field itself (a key, a Suggestion, a caret drag). Not a paste.
    public mutating func beginOwnEdit() {
        ownDepth += 1
        offer = nil
    }

    public mutating func endOwnEdit(before: String?, after: String?, document: UUID?) {
        ownDepth = max(0, ownDepth - 1)
        if let before {
            previous = Snapshot(before: before, after: after ?? "", document: document)
        }
    }

    /// Keyboard appeared, or the field was switched with no edit to read as a paste.
    public mutating func baseline(before: String?, after: String?, document: UUID?) {
        offer = nil
        guard let before else { previous = nil; return }
        previous = Snapshot(before: before, after: after ?? "", document: document)
    }

    /// `textDidChange`. `convert` runs only for a multi-character ASCII paste, and only on this call.
    public mutating func textChanged(before: String?, after: String?, document: UUID?, secure: Bool, convert: (String) -> String) {
        guard !suppressed(before: before, after: after, document: document, secure: secure) else { return }
        guard let before else { offer = nil; previous = nil; return }
        let snap = Snapshot(before: before, after: after ?? "", document: document)
        guard let prev = previous else { previous = snap; return }
        if prev.document != document { offer = nil; previous = snap; return }
        if prev == snap { return }
        previous = snap
        let grewAtCaret = LatinPaste.inserted(previous: prev.before, current: snap.before)
        guard let grewAtCaret, snap.after == prev.after, prev.before + prev.after != snap.before + snap.after else {
            offer = nil
            return
        }
        consider(grewAtCaret, convert: convert)
    }

    /// `selectionDidChange`. A caret move drops the offer. A change that also edits text waits for `textChanged`.
    public mutating func selectionChanged(before: String?, after: String?, document: UUID?) {
        guard ownDepth == 0 else { return }
        guard let before else { offer = nil; previous = nil; return }
        let snap = Snapshot(before: before, after: after ?? "", document: document)
        guard let prev = previous else { return }
        if prev.document != document { offer = nil; previous = snap; return }
        guard prev.before + prev.after == snap.before + snap.after else {
            if offer.map({ before.hasSuffix($0.pasted) }) != true { offer = nil }
            return
        }
        if snap.before != prev.before { offer = nil }
        previous = snap
    }

    /// The Clipboard panel or the Fresh clip inserted `text`. The caret must still sit just after it.
    public mutating func noteClipboardPaste(text: String, before: String?, after: String?, document: UUID?, secure: Bool, convert: (String) -> String) {
        if let before {
            previous = Snapshot(before: before, after: after ?? "", document: document)
        }
        guard !secure, let before, before.hasSuffix(text) else { offer = nil; return }
        consider(text, convert: convert)
    }

    /// True when this call must not detect a paste. Updates the baseline when it can.
    private mutating func suppressed(before: String?, after: String?, document: UUID?, secure: Bool) -> Bool {
        if ownDepth > 0 || secure {
            offer = nil
            if let before {
                previous = Snapshot(before: before, after: after ?? "", document: document)
            }
            return true
        }
        return false
    }

    private mutating func consider(_ text: String, convert: (String) -> String) {
        guard LatinPaste.isConvertible(text) else { offer = nil; return }
        let converted = convert(text)
        guard converted != text, LatinPaste.containsKhmer(converted) else { offer = nil; return }
        offer = PasteOffer(pasted: text, converted: converted)
    }
}
