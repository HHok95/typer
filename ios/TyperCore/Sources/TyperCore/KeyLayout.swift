import CoreGraphics
import Foundation

public enum KeyPage: Int { case letters, numbers, symbols }

/// Which system keyboard the field asked for. Pads replace the letter rows.
/// URL and email keep a space bar so a Khmer phrase can still take word spaces.
public enum KeyForm: Equatable {
    case text, email, url, webSearch, numberPad, decimalPad, phonePad

    public var isPad: Bool {
        switch self {
        case .numberPad, .decimalPad, .phonePad: return true
        default: return false
        }
    }
}

public enum KeyAction: Hashable {
    case char(String)
    case shift, symbols, page, backspace, globe, space, returnKey
    case dismiss
}

public struct Key: Equatable {
    public let action: KeyAction
    public let rect: CGRect
    /// Long-press list. Empty means no menu. The key's own character is added in front by `LongPressPanel`.
    public let longPress: [String]
    public init(action: KeyAction, rect: CGRect, longPress: [String] = []) {
        self.action = action
        self.rect = rect
        self.longPress = longPress
    }
}

/// Key frames for one width, measured against the iOS 26 system keyboard.
///
/// Phone portrait (844–874 pt iPhone, iOS 26.5, keys lined up with Apple's in the same field):
/// 6.5 pt side inset, 6 pt key gap, 11 pt row gap, 43 pt key caps, 7.9 pt continuous corners.
/// The prediction bar is 38 pt. Phone keys start 13 pt under that (51 pt), which is where the
/// system rows start. The last row ends 3 pt above the bottom of a third-party keyboard's view.
/// A 900 pt-or-taller phone uses 45 pt caps and 5 pt under the last row (269 pt). A home-button
/// phone uses 42 pt caps on a 54 pt pitch.
/// Landscape is 27.33 pt caps on a 35.33 pt pitch, return starting on letter column 8.
/// iPad figures are the docked and floating sizes measured the same way. The docked iPad keeps
/// 44 pt clear at the top because some apps draw the shortcut bar over a custom keyboard.
public struct KeyMetrics: Equatable {
    public var side: CGFloat
    public var gap: CGFloat
    public var rowGap: CGFloat
    public var keyHeight: CGFloat
    public var barHeight: CGFloat
    public var barGap: CGFloat
    public var keysBottom: CGFloat
    public var radius: CGFloat
    /// Landscape: return starts this many letter-pitches from the left inset. Nil uses the portrait row.
    public var returnColumn: CGFloat?
    /// Shift and delete as a fraction of a letter key. Nil uses Apple's portrait rule, 1.227 pitches minus 3 pt.
    public var modifierRatio: CGFloat?
    public var padDocked: Bool
    public var topClearance: CGFloat

    public init(side: CGFloat, gap: CGFloat, rowGap: CGFloat, keyHeight: CGFloat, barHeight: CGFloat,
                barGap: CGFloat, keysBottom: CGFloat, radius: CGFloat, returnColumn: CGFloat?,
                modifierRatio: CGFloat?, padDocked: Bool, topClearance: CGFloat) {
        self.side = side
        self.gap = gap
        self.rowGap = rowGap
        self.keyHeight = keyHeight
        self.barHeight = barHeight
        self.barGap = barGap
        self.keysBottom = keysBottom
        self.radius = radius
        self.returnColumn = returnColumn
        self.modifierRatio = modifierRatio
        self.padDocked = padDocked
        self.topClearance = topClearance
    }

    public var strip: CGFloat { topClearance + barHeight + barGap }

    public func height(extraRow: Bool) -> CGFloat {
        strip + 4 * keyHeight + 3 * rowGap + keysBottom + (extraRow ? keyHeight + rowGap : 0)
    }

    public static let radius: CGFloat = 7.9

    /// iOS 26 regular iPhone, portrait.
    public static let phone = KeyMetrics(
        side: 6.5, gap: 6, rowGap: 11, keyHeight: 43, barHeight: 38, barGap: 13, keysBottom: 3,
        radius: radius, returnColumn: nil, modifierRatio: nil, padDocked: false, topClearance: 0)

    public static let phoneLarge = KeyMetrics(
        side: 6.5, gap: 6, rowGap: 11, keyHeight: 45, barHeight: 38, barGap: 13, keysBottom: 5,
        radius: radius, returnColumn: nil, modifierRatio: nil, padDocked: false, topClearance: 0)

    public static let phoneHome = KeyMetrics(
        side: 6.5, gap: 6, rowGap: 12, keyHeight: 42, barHeight: 38, barGap: 13, keysBottom: 4,
        radius: radius, returnColumn: nil, modifierRatio: nil, padDocked: false, topClearance: 0)

    public static let phoneLandscape = KeyMetrics(
        side: 4, gap: 6, rowGap: 8, keyHeight: 82.0 / 3, barHeight: 42, barGap: 8, keysBottom: 4,
        radius: radius, returnColumn: 8, modifierRatio: 1.33, padDocked: false, topClearance: 0)

    public static let phoneLandscapeHome = KeyMetrics(
        side: 72, gap: 6, rowGap: 8, keyHeight: 82.0 / 3, barHeight: 42, barGap: 8, keysBottom: 4,
        radius: radius, returnColumn: 8, modifierRatio: 1.33, padDocked: false, topClearance: 0)

    public static func pad(short: CGFloat, landscape: Bool, floating: Bool) -> KeyMetrics {
        if floating {
            return KeyMetrics(
                side: 4, gap: 6, rowGap: 16.08, keyHeight: 38.25, barHeight: 44, barGap: 11, keysBottom: 14.75,
                radius: radius, returnColumn: nil, modifierRatio: 1.375, padDocked: false, topClearance: 0)
        }
        let bar: CGFloat = 44
        if short < 800 {
            return landscape
                ? KeyMetrics(side: 7, gap: 14, rowGap: 11.17, keyHeight: 74.67, barHeight: bar, barGap: 11,
                             keysBottom: 9.83, radius: radius, returnColumn: nil, modifierRatio: nil,
                             padDocked: true, topClearance: 44)
                : KeyMetrics(side: 6, gap: 12, rowGap: 9, keyHeight: 55.5, barHeight: bar, barGap: 8,
                             keysBottom: 8, radius: radius, returnColumn: nil, modifierRatio: nil,
                             padDocked: true, topClearance: 44)
        }
        if short < 1000 {
            return landscape
                ? KeyMetrics(side: 15, gap: 14, rowGap: 12.17, keyHeight: 73.67, barHeight: bar, barGap: 11,
                             keysBottom: 10.83, radius: radius, returnColumn: nil, modifierRatio: nil,
                             padDocked: true, topClearance: 44)
                : KeyMetrics(side: 9, gap: 10, rowGap: 9, keyHeight: 55.5, barHeight: bar, barGap: 8,
                             keysBottom: 8, radius: radius, returnColumn: nil, modifierRatio: nil,
                             padDocked: true, topClearance: 44)
        }
        return landscape
            ? KeyMetrics(side: 5, gap: 10, rowGap: 9, keyHeight: 79, barHeight: bar, barGap: 9,
                         keysBottom: 4, radius: radius, returnColumn: nil, modifierRatio: nil,
                         padDocked: true, topClearance: 44)
            : KeyMetrics(side: 3.5, gap: 7, rowGap: 7, keyHeight: 61.17, barHeight: bar, barGap: 7,
                         keysBottom: 3.83, radius: radius, returnColumn: nil, modifierRatio: nil,
                         padDocked: true, topClearance: 44)
    }

    /// `screen` is the device bounds in points. `compact` is an iPhone in landscape.
    public static func resolve(width: CGFloat, screen: CGSize, pad: Bool, compact: Bool) -> KeyMetrics {
        if pad {
            let short = min(screen.width, screen.height)
            let floating = width < 500
            let landscape = !floating && width > short + 40
            return self.pad(short: short, landscape: landscape, floating: floating)
        }
        let tall = max(screen.width, screen.height)
        if compact { return tall < 750 ? .phoneLandscapeHome : .phoneLandscape }
        if tall < 750 { return .phoneHome }
        if tall >= 900 { return .phoneLarge }
        return .phone
    }
}

/// Key frames in the keyboard view's coordinates. The SwiftUI keys are drawn from these and the UIKit touch layer
/// hit-tests against them, so what you see is what you hit.
public enum KeyLayout {
    public static var margin: CGFloat { KeyMetrics.phone.side }
    public static var gap: CGFloat { KeyMetrics.phone.gap }
    public static var keyHeight: CGFloat { KeyMetrics.phone.keyHeight }
    public static var rowGap: CGFloat { KeyMetrics.phone.rowGap }
    public static var barTop: CGFloat { 0 }
    public static var rowsTop: CGFloat { KeyMetrics.phone.strip }
    public static var height: CGFloat { KeyMetrics.phone.height(extraRow: false) }
    public static var khmerHeight: CGFloat { KeyMetrics.phone.height(extraRow: true) }

    /// Khmer punctuation that used to sit in the idle bar. It now lives on 123 and #+=, and on the period key.
    public static let khmerPunctuation = ["។", "៕", "ៗ", "៖"]

    private static let letters = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
    private static let numbers = ["1234567890", "-/:;()។៕ៗ៖", ".,?!'"]
    private static let symbols = ["[]{}#%^*+=", "_\\|~<>។៕ៗ៖", ".,?!'"]

    private static let letterAlternates: [String: [String]] = [
        "a": ["à", "á", "â", "ä", "æ", "ã", "å", "ā"],
        "c": ["ç", "ć", "č"],
        "e": ["è", "é", "ê", "ë", "ē", "ė", "ę"],
        "i": ["ì", "í", "î", "ï", "ī", "į"],
        "l": ["ł"],
        "n": ["ñ", "ń"],
        "o": ["ò", "ó", "ô", "ö", "œ", "ø", "ō", "õ"],
        "s": ["ß", "ś", "š"],
        "u": ["ù", "ú", "û", "ü", "ū"],
        "y": ["ÿ"],
        "z": ["ź", "ž", "ż"],
    ]

    /// `upper`: letters page with shift on. `khmer`: the Khmer layout's letters, four rows, while `page` is letters.
    public static func keys(width: CGFloat, page: KeyPage, upper: Bool, globe: Bool, khmer: Bool = false,
                            form: KeyForm = .text, metrics: KeyMetrics = .phone) -> [Key] {
        if form.isPad { return padKeys(width: width, form: form, globe: globe, metrics: metrics) }
        var out: [Key] = []
        let m = metrics
        let letter = letterWidth(width: width, metrics: m)
        let mod = modifierWidth(letter: letter, gap: m.gap, ratio: m.modifierRatio)

        if khmer && page == .letters {
            let kw = (width - 2 * m.side - 11 * m.gap) / 12
            let rows = upper ? KhmerKeys.shift : KhmerKeys.base
            for (i, row) in rows.enumerated() {
                let y = m.strip + CGFloat(i) * (m.keyHeight + m.rowGap)
                var x = m.side
                if i == 3 { add(&out, .shift, x, y, kw, m.keyHeight); x += kw + m.gap }
                for s in row {
                    add(&out, .char(s), x, y, kw, m.keyHeight, longPress: KhmerKeys.longPress[s] ?? [])
                    x += kw + m.gap
                }
                if i == 3 { add(&out, .backspace, x, y, kw, m.keyHeight) }
            }
            let y = m.strip + 4 * (m.keyHeight + m.rowGap)
            addBottom(&out, width: width, metrics: m, y: y, page: page, globe: globe, form: form, letter: letter, mod: mod)
            return out
        }

        let rows = [letters, numbers, symbols][page.rawValue]
        for i in 0..<3 {
            let y = m.strip + CGFloat(i) * (m.keyHeight + m.rowGap)
            let chars = Array(rows[i])
            if i == 2 {
                add(&out, page == .letters ? .shift : .symbols, m.side, y, mod, m.keyHeight)
                if page == .letters {
                    let total = CGFloat(chars.count) * letter + CGFloat(chars.count - 1) * m.gap
                    var x = (width - total) / 2
                    for c in chars {
                        let s = String(c)
                        let shown = upper ? s.uppercased() : s
                        add(&out, .char(shown), x, y, letter, m.keyHeight, longPress: alternates(shown, page: page, upper: upper))
                        x += letter + m.gap
                    }
                } else {
                    let pitch = letter + m.gap
                    let edge = max(m.gap, 1.5 * pitch - mod)
                    let count = CGFloat(chars.count)
                    let middle = (width - 2 * m.side - 2 * mod - 2 * edge - (count - 1) * m.gap) / count
                    var x = m.side + mod + edge
                    for c in chars {
                        let s = String(c)
                        add(&out, .char(s), x, y, middle, m.keyHeight, longPress: alternates(s, page: page, upper: false))
                        x += middle + m.gap
                    }
                }
                add(&out, .backspace, width - m.side - mod, y, mod, m.keyHeight)
            } else {
                let count = CGFloat(chars.count)
                let total = count * letter + (count - 1) * m.gap
                var x = (width - total) / 2
                for c in chars {
                    let s = String(c)
                    let shown = page == .letters && upper ? s.uppercased() : s
                    add(&out, .char(shown), x, y, letter, m.keyHeight,
                        longPress: alternates(shown, page: page, upper: page == .letters && upper))
                    x += letter + m.gap
                }
            }
        }
        let y = m.strip + 3 * (m.keyHeight + m.rowGap)
        addBottom(&out, width: width, metrics: m, y: y, page: page, globe: globe, form: form, letter: letter, mod: mod)
        return out
    }

    public static func letterWidth(width: CGFloat, metrics: KeyMetrics, columns: CGFloat = 10) -> CGFloat {
        (width - 2 * metrics.side - (columns - 1) * metrics.gap) / columns
    }

    /// Apple's portrait shift and delete: 1.227 letter-pitches, minus 3 pt.
    public static func modifierWidth(letter: CGFloat, gap: CGFloat, ratio: CGFloat?) -> CGFloat {
        if let ratio { return ratio * letter }
        return 1.227 * (letter + gap) - 3
    }

    private static func alternates(_ s: String, page: KeyPage, upper: Bool) -> [String] {
        if s == "." || s == "。" { return ["…", "។", "៕", "ៗ", "៖"] }
        if page != .letters {
            return symbolAlternates(s, page: page)
        }
        guard let list = letterAlternates[s.lowercased()] else { return [] }
        if !upper { return list }
        return list.map { $0.uppercased() }.filter { $0.count == 1 }
    }

    /// Symbols the Khmer marks replace, kept on a long-press so nothing is only gone.
    private static func symbolAlternates(_ s: String, page: KeyPage) -> [String] {
        switch (page, s) {
        case (.numbers, "។"): return ["$", "€", "¢"]
        case (.numbers, "៕"): return ["&", "§"]
        case (.numbers, "ៗ"): return ["@"]
        case (.numbers, "៖"): return ["\"", "“", "”", "«", "»"]
        case (.numbers, "-"): return ["–", "—", "•"]
        case (.numbers, "?"): return ["¿"]
        case (.numbers, "!"): return ["¡"]
        case (.numbers, "'"): return ["‘", "’"]
        case (.numbers, "0"): return ["°"]
        case (.symbols, "។"): return ["€"]
        case (.symbols, "៕"): return ["£"]
        case (.symbols, "ៗ"): return ["¥"]
        case (.symbols, "៖"): return ["•"]
        case (.symbols, "?"): return ["¿"]
        case (.symbols, "!"): return ["¡"]
        case (.symbols, "'"): return ["‘", "’"]
        default: return []
        }
    }

    private static func add(_ out: inout [Key], _ action: KeyAction, _ x: CGFloat, _ y: CGFloat,
                            _ w: CGFloat, _ h: CGFloat, longPress: [String] = []) {
        guard w > 1, h > 1 else { return }
        if case .char(let s) = action, out.contains(where: { $0.action == .char(s) }) { return }
        out.append(Key(action: action, rect: CGRect(x: x, y: y, width: w, height: h), longPress: longPress))
    }

    /// The bottom row. Phone portrait gives 123, the space bar and return the iOS 26 shares,
    /// about 23/47/23 of the three keys (iPhone 16e, light and dark, the same frames).
    /// A globe or a search period comes out of the space bar, so 123 does not shrink.
    /// Email, URL and the iPad keep their own rows.
    private static func addBottom(_ out: inout [Key], width: CGFloat, metrics m: KeyMetrics, y: CGFloat,
                                  page: KeyPage, globe: Bool, form: KeyForm, letter: CGFloat, mod: CGFloat) {
        let left = m.side
        let right = width - m.side
        let gap = m.gap
        let pitch = letter + gap
        let h = m.keyHeight
        if m.returnColumn != nil, form == .text || form == .webSearch {
            addLandscapeBottom(out: &out, left: left, right: right, y: y, h: h, gap: gap, pitch: pitch,
                               letter: letter, page: page, globe: globe, form: form, column: m.returnColumn!,
                               padDocked: m.padDocked)
            return
        }
        if form == .email || form == .url || (m.returnColumn != nil && form != .text) {
            addFlexBottom(&out, left: left, right: right, y: y, h: h, gap: gap, letter: letter, mod: mod,
                          page: page, globe: globe, form: form, padDocked: m.padDocked)
            return
        }
        if usesPhonePortraitBottom(m) {
            addPhonePortraitBottom(&out, left: left, right: right, y: y, h: h, gap: gap, letter: letter,
                                   globe: globe, form: form)
            return
        }

        let blockEnd = left + 2.5 * pitch - gap
        let returnStart = left + (form == .webSearch ? 8.25 : 7.5) * pitch
        var lead: [KeyAction] = [.page]
        if globe { lead.append(.globe) }
        let slots = globe ? lead.count : 2
        let blockW = (blockEnd - left - CGFloat(slots - 1) * gap) / CGFloat(slots)
        var x = left
        for action in lead {
            add(&out, action, x, y, blockW, h)
            x += blockW + gap
        }
        var spaceEnd = min(returnStart, right) - gap
        if form == .webSearch {
            spaceEnd -= pitch
            add(&out, .char("."), spaceEnd + gap, y, letter, h, longPress: alternates(".", page: .numbers, upper: false))
        }
        var returnEnd = right
        if m.padDocked {
            returnEnd = right - letter - gap
        }
        let spaceW = spaceEnd - x
        if spaceW > 1 { add(&out, .space, x, y, spaceW, h) }
        if returnEnd - returnStart > 1 { add(&out, .returnKey, returnStart, y, returnEnd - returnStart, h) }
        if m.padDocked { add(&out, .dismiss, right - letter, y, letter, h) }
    }

    /// Phone portrait only. Floating iPad and landscape use the other rows.
    private static func usesPhonePortraitBottom(_ m: KeyMetrics) -> Bool {
        m.returnColumn == nil && !m.padDocked && m.side >= 6 && m.gap == 6 && m.topClearance == 0
    }

    /// 123 and return each take 23 of 93 shares. The space bar takes 47. Light and dark use this same row.
    private static func addPhonePortraitBottom(_ out: inout [Key], left: CGFloat, right: CGFloat, y: CGFloat,
                                               h: CGFloat, gap: CGFloat, letter: CGFloat,
                                               globe: Bool, form: KeyForm) {
        let keySpan = right - left - 2 * gap
        let share = keySpan / 93
        let pageW = share * 23
        let returnW = share * 23
        var spaceW = keySpan - pageW - returnW
        if globe { spaceW -= letter + gap }
        if form == .webSearch { spaceW -= letter + gap }
        var x = left
        add(&out, .page, x, y, pageW, h)
        x += pageW + gap
        if globe {
            add(&out, .globe, x, y, letter, h)
            x += letter + gap
        }
        if spaceW > 1 {
            add(&out, .space, x, y, spaceW, h)
            x += spaceW + gap
        }
        if form == .webSearch {
            add(&out, .char("."), x, y, letter, h, longPress: alternates(".", page: .numbers, upper: false))
            x += letter + gap
        }
        add(&out, .returnKey, x, y, returnW, h)
    }

    private static func addLandscapeBottom(out: inout [Key], left: CGFloat, right: CGFloat, y: CGFloat, h: CGFloat,
                                           gap: CGFloat, pitch: CGFloat, letter: CGFloat, page: KeyPage, globe: Bool,
                                           form: KeyForm, column: CGFloat, padDocked: Bool) {
        var lead: [KeyAction] = [.page]
        if globe { lead.append(.globe) }
        for (i, action) in lead.enumerated() {
            let x = left + CGFloat(i) * pitch
            add(&out, action, x, y, letter, h)
        }
        let returnStart = left + column * pitch
        var returnEnd = right
        if padDocked { returnEnd = right - letter - gap }
        let spaceX = left + CGFloat(lead.count) * pitch
        var spaceEnd = returnStart - gap
        if form == .webSearch {
            spaceEnd -= pitch
            add(&out, .char("."), spaceEnd + gap, y, letter, h, longPress: alternates(".", page: .numbers, upper: false))
        }
        if spaceEnd - spaceX > 1 { add(&out, .space, spaceX, y, spaceEnd - spaceX, h) }
        if returnEnd - returnStart > 1 { add(&out, .returnKey, returnStart, y, returnEnd - returnStart, h) }
        if padDocked { add(&out, .dismiss, right - letter, y, letter, h) }
        _ = page
    }

    private static func addFlexBottom(_ out: inout [Key], left: CGFloat, right: CGFloat, y: CGFloat, h: CGFloat,
                                      gap: CGFloat, letter: CGFloat, mod: CGFloat, page: KeyPage, globe: Bool,
                                      form: KeyForm, padDocked: Bool) {
        var fixed: [(KeyAction, CGFloat)] = [(.page, mod)]
        if globe { fixed.append((.globe, mod)) }
        switch form {
        case .email:
            fixed.append((.char("@"), letter))
            fixed.append((.char("."), letter))
        case .url:
            fixed.append((.char("."), letter))
            fixed.append((.char("/"), letter))
            fixed.append((.char(".com"), max(letter * 1.7, 52)))
        case .webSearch:
            break
        default:
            break
        }
        let returnW = max(mod, letter * 2.1)
        var tail: [(KeyAction, CGFloat)] = []
        if form == .webSearch {
            tail.append((.char("."), letter))
        }
        tail.append((.returnKey, returnW))
        if padDocked { tail.append((.dismiss, letter)) }
        let used = (fixed + tail).reduce(CGFloat(0)) { $0 + $1.1 }
        let spaces = CGFloat(fixed.count + tail.count)
        let spaceW = right - left - used - spaces * gap
        var x = left
        for (action, w) in fixed {
            let alts = actionChar(action).flatMap { alternates($0, page: .numbers, upper: false) } ?? []
            add(&out, action, x, y, w, h, longPress: alts)
            x += w + gap
        }
        if spaceW > 1 {
            add(&out, .space, x, y, spaceW, h)
            x += spaceW + gap
        }
        for (action, w) in tail {
            let alts = actionChar(action).flatMap { alternates($0, page: .numbers, upper: false) } ?? []
            add(&out, action, x, y, w, h, longPress: alts)
            x += w + gap
        }
        _ = page
    }

    private static func actionChar(_ action: KeyAction) -> String? {
        if case .char(let s) = action { return s }
        return nil
    }

    private static func padKeys(width: CGFloat, form: KeyForm, globe: Bool, metrics m: KeyMetrics) -> [Key] {
        var rows: [[KeyAction]]
        switch form {
        case .decimalPad:
            rows = [
                [.char("1"), .char("2"), .char("3")],
                [.char("4"), .char("5"), .char("6")],
                [.char("7"), .char("8"), .char("9")],
                [.char("."), .char("0"), .backspace],
            ]
        case .phonePad:
            var bottom: [KeyAction] = [.char("*"), .char("0"), .char("#"), .backspace]
            if globe { bottom.insert(.globe, at: 0) }
            rows = [
                [.char("1"), .char("2"), .char("3")],
                [.char("4"), .char("5"), .char("6")],
                [.char("7"), .char("8"), .char("9")],
                bottom,
            ]
        default:
            var bottom: [KeyAction] = [.char("0"), .backspace]
            if globe { bottom.insert(.globe, at: 0) }
            rows = [
                [.char("1"), .char("2"), .char("3")],
                [.char("4"), .char("5"), .char("6")],
                [.char("7"), .char("8"), .char("9")],
                bottom,
            ]
        }
        var out: [Key] = []
        let left = m.side
        let right = width - m.side
        for (i, row) in rows.enumerated() {
            let y = m.strip + CGFloat(i) * (m.keyHeight + m.rowGap)
            let n = CGFloat(row.count)
            let w = (right - left - (n - 1) * m.gap) / n
            var x = left
            for action in row {
                let alts: [String] = actionChar(action) == "0" ? ["+"] : actionChar(action) == "." ? alternates(".", page: .numbers, upper: false) : []
                add(&out, action, x, y, w, m.keyHeight, longPress: alts)
                x += w + m.gap
            }
        }
        return out
    }

    /// The key containing the point, else the nearest by distance to its rect: no dead zones in gaps or at the edges.
    public static func hit(_ p: CGPoint, in keys: [Key]) -> Key? {
        func dist(_ r: CGRect) -> CGFloat {
            hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY))
        }
        return keys.min { dist($0.rect) < dist($1.rect) }
    }
}

/// A held key's long-press panel: the key's own text then its list, one cell each, in a row above the key. Cell 0
/// sits over the key and the list runs toward the keyboard's wider half (leftward near the right edge);
/// the row is then shifted inside the keyboard if it overhangs.
public struct LongPressPanel: Equatable {
    public static let cellHeight: CGFloat = 48
    public let options: [String]
    /// `cells[i]` shows `options[i]`.
    public let cells: [CGRect]

    public init(key: Key, width: CGFloat) {
        let own: [String] = if case .char(let t) = key.action { [t] } else { [] }
        self.init(options: own + key.longPress, above: key.rect, width: width)
    }

    /// The same panel above any rect.
    public init(options: [String], above r: CGRect, width: CGFloat) {
        self.options = options
        let cw = r.width + 8
        let step = r.midX < width / 2 ? cw : -cw
        // The top row starts under the suggestion bar. A 48 pt cell would cover that key, so the cell shrinks to fit.
        let gap: CGFloat = 4
        let h = min(Self.cellHeight, max(r.minY - gap, 1))
        let y = max(0, r.minY - gap - h)
        let xs = options.indices.map { r.midX - cw / 2 + CGFloat($0) * step }
        let lo = xs.min()!, hi = xs.max()! + cw, m = KeyLayout.margin
        let dx = lo < m ? m - lo : hi > width - m ? width - m - hi : 0
        cells = xs.map { CGRect(x: $0 + dx, y: y, width: cw, height: h) }
    }

    /// The option under a finger at `x`; past either end, the end cell.
    public func index(at x: CGFloat) -> Int {
        cells.indices.min { abs(cells[$0].midX - x) < abs(cells[$1].midX - x) }!
    }
}

public enum KeyEffect: Equatable {
    case press
    case fire(KeyAction)
    case startRepeat, stopRepeat
}

/// Touch semantics like Apple's keyboard. Keys fire on touch-up for the key under the finger; a new touch finishes
/// every earlier one at once (rollover), so at most one touch is live. Backspace fires on touch-down and repeats.
public struct KeyTouches<ID: Hashable> {
    private var held: (id: ID, key: Key, repeating: Bool)?
    public init() {}

    public var pressed: [Key] { held.map { [$0.key] } ?? [] }

    public mutating func down(_ id: ID, _ key: Key) -> [KeyEffect] {
        var fx: [KeyEffect] = []
        if let h = held { fx.append(h.repeating ? .stopRepeat : .fire(h.key.action)) }
        fx.append(.press)
        held = (id, key, key.action == .backspace)
        if key.action == .backspace { fx += [.fire(.backspace), .startRepeat] }
        return fx
    }

    public mutating func move(_ id: ID, _ key: Key) -> [KeyEffect] {
        guard let h = held, h.id == id, h.key != key else { return [] }
        held = (id, key, false)
        return h.repeating ? [.stopRepeat] : []
    }

    public mutating func up(_ id: ID, _ key: Key) -> [KeyEffect] {
        guard let h = held, h.id == id else { return [] }
        held = nil
        return h.repeating ? [.stopRepeat] : [.fire(key.action)]
    }

    public mutating func cancel(_ id: ID) -> [KeyEffect] {
        guard let h = held, h.id == id else { return [] }
        held = nil
        return h.repeating ? [.stopRepeat] : []
    }
}

/// The space-bar trackpad: hold space, then the finger moves the caret, including while a phrase is open.
/// `move(to:)` turns finger travel into whole clusters (horizontal) and lines (vertical), carrying the remainder.
/// Faster horizontal travel moves more clusters per pt, up to 2x.
public struct Trackpad {
    public static let stepX: CGFloat = 7
    public static let stepY: CGFloat = 22
    public static let holdTime = 0.35
    private var last: CGPoint
    private var remX: CGFloat = 0
    private var remY: CGFloat = 0
    public init(at p: CGPoint) { last = p }

    public mutating func move(to p: CGPoint, dt: TimeInterval = 0) -> (dx: Int, dy: Int) {
        let mx = p.x - last.x
        let speed = dt > 0 ? abs(mx) / CGFloat(dt) : 0
        let gain = 1 + min(1, max(0, (speed - 150) / 600))
        remX += mx * gain / Self.stepX
        remY += (p.y - last.y) / Self.stepY
        last = p
        let dx = Int(remX.rounded(.towardZero)), dy = Int(remY.rounded(.towardZero))
        remX -= CGFloat(dx)
        remY -= CGFloat(dy)
        return (dx, dy)
    }
}
