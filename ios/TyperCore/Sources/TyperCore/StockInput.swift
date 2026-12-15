import Foundation

/// How fast a held delete repeats. The touch-down already deleted once. Tick 0 is the first repeat,
/// after `initialDelay`. Characters speed up, then each tick removes a whole word.
public enum DeletePace: Equatable {
    case character(UInt64)
    case word(UInt64)

    public static let initialDelay: UInt64 = 400_000_000

    public static func pace(tick: Int) -> DeletePace {
        if tick < 8 { return .character(100_000_000) }
        if tick < 18 { return .character(50_000_000) }
        return .word(90_000_000)
    }

    public var nanoseconds: UInt64 {
        switch self {
        case .character(let n), .word(let n): return n
        }
    }

    public var deletesWord: Bool {
        if case .word = self { return true }
        return false
    }
}

/// Characters to remove so the word before the caret is gone. Trailing spaces go with the word
/// before them, matching a held delete once it has sped up to words.
public enum WordChop {
    public static func characters(in text: String) -> Int {
        var n = 0
        var rest = Substring(text)
        while let c = rest.last, c.isWhitespace {
            rest.removeLast()
            n += 1
        }
        while let c = rest.last, !c.isWhitespace {
            rest.removeLast()
            n += 1
        }
        return n
    }
}

/// Two spaces in a row become ". " when a letter or number sits before the first space.
public enum SpacePeriod {
    public static func apply(before: String?) -> Bool {
        guard let before, before.count >= 2 else { return false }
        let chars = Array(before)
        guard chars[chars.count - 1] == " " else { return false }
        let prev = chars[chars.count - 2]
        return prev.isLetter || prev.isNumber
    }
}

/// On the 123 and #+= pages, these insertions go back to letters, as on the system keyboard.
public enum LayerReturn {
    public static func toLetters(_ text: String) -> Bool {
        switch text {
        case " ", ".", ",", "?", "!", "'", "។", "៕", "៖", ".com": return true
        default: return false
        }
    }
}

/// `enablesReturnKeyAutomatically`: the return key stays quiet while the field is empty.
/// A nil context is not treated as empty. Some fields never report their text.
public enum ReturnGate {
    public static func enabled(automatic: Bool, before: String?, after: String?, composing: Bool) -> Bool {
        guard automatic, !composing else { return true }
        if before == nil, after == nil { return true }
        return !(before ?? "").isEmpty || !(after ?? "").isEmpty
    }
}

/// One text replacement from `UILexicon`: the shortcut the user typed, and the text to insert.
public struct LexiconSwap: Equatable {
    public var userInput: String
    public var documentText: String
    public init(userInput: String, documentText: String) {
        self.userInput = userInput
        self.documentText = documentText
    }
}

public enum LexiconReplace {
    /// The word at the end of `before` matches a shortcut. `drop` is how many characters to delete first.
    public static func match(before: String?, entries: [LexiconSwap]) -> (drop: Int, insert: String)? {
        guard let before, let last = before.last, !last.isWhitespace else { return nil }
        let word = String(before.reversed().prefix { !$0.isWhitespace }.reversed())
        guard word.count > 1 else { return nil }
        let hit = entries.first { $0.userInput.compare(word, options: .caseInsensitive) == .orderedSame }
        guard let hit, hit.documentText != word else { return nil }
        return (word.count, hit.documentText)
    }
}

/// The idle suggestion bar's one line of help. It hides on the first keystroke.
/// It stops for good after it has been used, or shown `limit` times.
public enum BarHint {
    public static let limit = 3

    public static func text(khmer: Bool) -> String {
        khmer ? "ចុច EN ដើម្បីវាយអង់គ្លេស" : "Tap EN to type English"
    }

    public static func shows(timesShown: Int, used: Bool) -> Bool {
        !used && timesShown < limit
    }
}

/// `hint.shown` and `hint.used` live in the extension's own defaults. No Full Access.
public struct HintRecord: Equatable {
    public var shown: Int
    public var used: Bool

    public init(shown: Int, used: Bool) {
        self.shown = shown
        self.used = used
    }

    public var visible: Bool { BarHint.shows(timesShown: shown, used: used) }

    public static func load(_ d: UserDefaults = .standard) -> HintRecord {
        HintRecord(shown: d.integer(forKey: "hint.shown"), used: d.bool(forKey: "hint.used"))
    }

    public func save(_ d: UserDefaults = .standard) {
        d.set(shown, forKey: "hint.shown")
        d.set(used, forKey: "hint.used")
    }
}

/// The "." shortcut. On unless the Companion app wrote `periodShortcut` off.
/// The keyboard can read that only with Full Access. Otherwise it stays on.
public enum PeriodSettings {
    public static let key = "periodShortcut"
    public static func isOn(_ defaults: UserDefaults?) -> Bool {
        defaults?.object(forKey: key) as? Bool ?? true
    }
}
