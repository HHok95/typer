import SwiftUI

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel
    let onCandidate: (Int) -> Void
    let onLatin: () -> Void
    let onEnglishWord: (Int) -> Void
    let onEnglish: () -> Void
    let onKhmerScript: () -> Void
    let onClipboard: () -> Void
    let onPaste: () -> Void
    let onEmoji: (String) -> Void
    let onClip: (String) -> Void
    let onClearClips: () -> Void
    let onPinClip: (Clip) -> Void
    let onHold: (EmojiHold) -> Void
    let onSearch: () -> Void
    let onGlobe: () -> Void
    let onLetters: () -> Void
    let onDelete: () -> Void

    @Environment(\.colorScheme) private var scheme
    private var palette: KeyPalette { KeyPalette.resolve(scheme) }
    /// iOS 26 draws the rounded keyboard container behind the extension. Painting our own tray
    /// leaves that container as a second band along the top. A clear view lets it show through.
    private var usesSystemTray: Bool {
        if #available(iOS 26, *) { return true }
        return false
    }

    /// Keys are drawn only. The UIKit TouchLayer above this view takes every touch on them.
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .topLeading) {
                if model.showEmoji && !model.emojiSearching {
                    EmojiPanel(sections: model.emojiSections, onPick: onEmoji, tones: model.emojiTones, display: model.emojiDisplay, onHold: onHold, onSearch: onSearch,
                               globe: model.needsGlobe, onGlobe: onGlobe, onLetters: onLetters, onDelete: onDelete)
                        .frame(height: model.height)
                    if let p = model.panel { longPressPanel(p) }
                } else {
                    if model.emojiSearching {
                        EmojiSearchBar(query: model.emojiQuery, results: model.emojiResults, onPick: onEmoji)
                            .padding(.horizontal, model.metrics.side)
                            .padding(.top, model.metrics.topClearance + 4)
                    } else {
                        suggestionBar
                            .padding(.top, model.metrics.topClearance)
                    }
                    if model.showClipboard {
                        clipboardPanel
                            .padding(.horizontal, model.metrics.side)
                            .offset(y: model.metrics.strip)
                    }
                    let keys = model.keys(width: width)
                    ZStack(alignment: .topLeading) {
                        ForEach(keys, id: \.action) { key in
                            keyView(key)
                                .frame(width: key.rect.width, height: key.rect.height)
                                .offset(x: key.rect.minX, y: key.rect.minY)
                        }
                        ForEach(keys.filter { isPreviewed($0) }, id: \.action) { key in preview(key, width: width) }
                        if let p = model.panel { longPressPanel(p) }
                    }
                    .id("\(model.layout)\(model.page)\(model.form)")
                    .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
        }
        .background(usesSystemTray ? Color.clear : palette.tray)
        .ignoresSafeArea()
    }

    // MARK: suggestion bar

    private struct Slot {
        var text: String
        var enabled: Bool
        var tap: () -> Void
    }

    /// Three QuickType slots. The centre is the top Khmer pick. The right slot is the Latin you typed, in quotes.
    private var slots: [Slot] {
        if !model.typed.isEmpty {
            let s = model.suggestions
            return [
                Slot(text: s.count > 1 ? s[1] : "", enabled: s.count > 1) { onCandidate(1) },
                Slot(text: s.first ?? model.typed, enabled: true) { s.isEmpty ? onLatin() : onCandidate(0) },
                Slot(text: "\u{201C}\(model.typed)\u{201D}", enabled: true, tap: onLatin),
            ]
        }
        let w = model.englishWords
        guard w.count > 1 else { return [] }
        return [
            Slot(text: w.count > 2 ? w[2] : "", enabled: w.count > 2) { onEnglishWord(2) },
            Slot(text: w[1], enabled: true) { onEnglishWord(1) },
            Slot(text: "\u{201C}\(w[0])\u{201D}", enabled: true) { onEnglishWord(0) },
        ]
    }

    private var pasteLabel: String? {
        if model.showClipboard || model.emojiSearching { return nil }
        if let fresh = model.fresh { return fresh }
        if model.freshPending { return "Paste" }
        return nil
    }

    private var suggestionBar: some View {
        HStack(spacing: 0) {
            modeButton("EN", selected: model.layout == .sing && model.mode == "EN", enabled: model.canToggle, onEnglish)
                .accessibilityLabel("English")
            modeButton("ក", selected: model.layout == .khmer, enabled: model.canSwitch, onKhmerScript)
                .accessibilityLabel("Khmer letters")
            Group {
                if let paste = pasteLabel {
                    Text(oneLine(paste))
                        .font(.system(size: 17))
                        .foregroundColor(palette.label)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .onTouchUp(onPaste)
                } else if slots.isEmpty {
                    restingSlots(model.hint)
                } else {
                    ForEach(Array(slots.enumerated()), id: \.offset) { i, slot in
                        if i > 0 { barDivider }
                        Text(slot.text)
                            .font(.system(size: 17))
                            .foregroundColor(palette.label)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                            .onTouchUp { if slot.enabled { slot.tap() } }
                    }
                }
            }
            if showClipboardButton {
                Image(systemName: model.showClipboard ? "clipboard.fill" : "clipboard")
                    .font(.system(size: 18))
                    .foregroundColor(palette.label)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .onTouchUp(onClipboard)
                    .accessibilityLabel("Clipboard")
            }
        }
        .padding(.leading, 2)
        .padding(.trailing, showClipboardButton ? 2 : 0)
        // The stock bar fills the strip above the keys. Keys stay where they already line up.
        .frame(height: model.metrics.barHeight + model.metrics.barGap)
    }

    private var showClipboardButton: Bool {
        model.clipboardAllowed && model.typed.isEmpty && model.englishWords.isEmpty && !model.emojiSearching
    }

    private var barDivider: some View {
        Rectangle().fill(palette.divider).frame(width: KeyStyle.hairline).padding(.vertical, 10)
    }

    /// Two faint rules, as on the system bar at rest, whether or not the centre slot has the hint.
    private func restingSlots(_ hint: String?) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
            barDivider
            Group {
                if let hint {
                    Text(hint)
                        .font(.system(size: 15))
                        .foregroundColor(palette.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            barDivider
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func modeButton(_ title: String, selected: Bool, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Text(title)
            .font(.system(size: 16, weight: selected ? .semibold : .regular))
            .foregroundColor(selected ? palette.label : palette.secondary)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.35)
            .onTouchUp { if enabled { action() } }
    }

    private func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // MARK: keys

    private struct Look {
        var text: String?
        var image: String?
        var role = KeyRole.function
        var font: CGFloat = 16
        var secondary = false
    }

    private var letterFont: CGFloat { model.metrics.keyHeight >= 40 ? 22 : max(15, model.metrics.keyHeight * 0.62) }
    private var functionFont: CGFloat { model.metrics.keyHeight >= 40 ? 16 : 13 }
    private var symbolFont: CGFloat { model.metrics.keyHeight >= 40 ? 20 : 15 }

    private func look(_ action: KeyAction) -> Look {
        switch action {
        case .char(let c):
            let khmer = model.layout == .khmer && model.page == .letters
            return Look(text: c, role: .letter, font: khmer ? min(letterFont, 22) : letterFont)
        case .shift:
            let on = model.shift != .off
            return Look(image: model.shift == .lock ? "capslock.fill" : on ? "shift.fill" : "shift",
                        role: on ? .shiftOn : .function, font: symbolFont)
        case .symbols:
            return Look(text: model.page == .numbers ? "#+=" : "123", font: functionFont)
        case .page:
            return Look(text: model.emojiSearching ? "ABC" : model.page == .letters ? "123" : "ABC", font: functionFont)
        case .emoji:
            return Look(image: "face.smiling", font: symbolFont)
        case .backspace:
            return Look(image: "delete.left", font: symbolFont)
        case .globe:
            return Look(image: "globe", font: symbolFont)
        case .space:
            return Look(role: .letter)
        case .returnKey where model.emojiSearching:
            return Look(text: "done", font: functionFont)
        case .returnKey where !model.returnProminent:
            return Look(image: "return.left", font: symbolFont)
        case .returnKey:
            return Look(text: model.returnLabel, role: .prominent, font: functionFont)
        case .dismiss:
            return Look(image: "keyboard.chevron.compact.down", font: symbolFont)
        }
    }

    private func isPressed(_ key: Key) -> Bool { model.pressed.contains { $0.action == key.action } }

    private func isPreviewed(_ key: Key) -> Bool {
        guard !model.metrics.padDocked, model.panel == nil else { return false }
        if case .char = key.action { return isPressed(key) }
        return false
    }

    private func keyView(_ key: Key) -> some View {
        let l = look(key.action)
        let pressed = isPressed(key) && !isPreviewed(key)
        let disabled = key.action == .returnKey && !model.returnEnabled
        return ZStack {
            keyCap(role: pressed ? .pressed(l.role) : KeyCapRole(l.role), radius: model.metrics.radius)
            if model.trackpad {
                EmptyView()
            } else if let text = l.text, !(key.action == .space && pressed) {
                Text(text)
                    .font(.system(size: l.font, weight: .regular))
                    .foregroundColor(ink(l))
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .padding(.horizontal, 2)
            } else if let image = l.image {
                Image(systemName: image)
                    .font(.system(size: l.font, weight: .regular))
                    .foregroundColor(ink(l))
            }
        }
        .opacity(disabled ? 0.4 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName(key, l))
    }

    private func accessibilityName(_ key: Key, _ l: Look) -> String {
        switch key.action {
        case .char(let c): return c
        case .shift: return "shift"
        case .symbols, .page: return l.text ?? ""
        case .emoji: return "emoji"
        case .backspace: return "delete"
        case .globe: return "Next keyboard"
        case .space: return model.tipKhmer ? "ដកឃ្លា" : "space"
        case .returnKey: return model.returnLabel
        case .dismiss: return "Hide keyboard"
        }
    }

    /// The system framebuffer goes from the key fill straight to the tray, with no lip and no darker band.
    @ViewBuilder private func keyCap(role: KeyCapRole, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(role.color(in: palette))
    }

    private func ink(_ look: Look) -> Color {
        if look.role == .prominent { return .white }
        if look.role == .shiftOn { return .black }
        return look.secondary ? palette.secondary : palette.label
    }

    private func preview(_ key: Key, width: CGFloat) -> some View {
        let h: CGFloat = 54
        let w = min(max(key.rect.width + 16, 44), 76)
        let y = max(0, key.rect.minY - h - 6)
        let x = min(max(4, key.rect.midX - w / 2), width - w - 4)
        return Text(look(key.action).text ?? "")
            .font(.system(size: 32))
            .foregroundColor(palette.label)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: w, height: h)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(palette.letter)
                    .shadow(color: Color.black.opacity(0.18), radius: 6, x: 0, y: 2)
            )
            .offset(x: x, y: y)
    }

    private func longPressPanel(_ p: LongPressPanel) -> some View {
        let all = p.cells.reduce(p.cells[0]) { $0.union($1) }
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.letter)
                .shadow(color: Color.black.opacity(0.18), radius: 8, x: 0, y: 2)
                .frame(width: all.width, height: all.height)
            ForEach(p.cells.indices, id: \.self) { i in
                let label = KhmerKeys.optionLabel(for: p.options[i])
                let selected = i == model.panelSelected
                optionText(label)
                    .foregroundColor(palette.label)
                    .frame(width: p.cells[i].width - 4, height: p.cells[i].height - 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(selected ? palette.pressed : Color.clear)
                    )
                    .frame(width: p.cells[i].width, height: p.cells[i].height)
                    .offset(x: p.cells[i].minX - all.minX, y: 0)
            }
        }
        .offset(x: all.minX, y: all.minY)
    }

    @ViewBuilder private func optionText(_ label: String) -> some View {
        if label.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation }) {
            Text(label).font(.system(size: EmojiCellView.drawSize)).scaleEffect(26 / EmojiCellView.drawSize)
        } else {
            Text(label).font(.system(size: label.count > 1 ? 12 : 26)).lineLimit(1).minimumScaleFactor(0.5)
        }
    }

    // MARK: clipboard

    private var clipboardPanel: some View {
        scrollPanel {
            ForEach(Array(model.clips.enumerated()), id: \.offset) { _, c in
                panelRow(AttributedString(c.line), plain: true, pinButton: true) { onClip(c.text) }
                    .overlay(alignment: .trailing) {
                        Button { onPinClip(c) } label: {
                            Image(systemName: c.isPinned ? "pin.fill" : "pin").font(.system(size: 16))
                                .foregroundColor(c.isPinned ? palette.label : palette.secondary)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel(c.isPinned ? "Unpin" : "Pin")
                    }
            }
            if model.clips.isEmpty {
                Text("Text you copy shows here for an hour").font(.system(size: 16)).foregroundColor(palette.secondary)
                    .multilineTextAlignment(.center).padding(.horizontal, 12).padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
            } else if model.clips.contains(where: { !$0.isPinned }) {
                Button(action: onClearClips) {
                    Text("Clear all").font(.system(size: 17, weight: .semibold)).foregroundColor(.red)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }
            }
        }
        .frame(height: model.height - model.metrics.strip - 4)
    }

    private func scrollPanel<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        ScrollView {
            VStack(spacing: 0) { rows() }
        }
        .contentMargins(.vertical, 4, for: .scrollContent)
        .noScrollEdgeBlur()
        .background(palette.letter)
        .clipShape(RoundedRectangle(cornerRadius: model.metrics.radius, style: .continuous))
    }

    private func panelRow(_ text: AttributedString, plain: Bool = false, pinButton: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(text).font(.system(size: 20)).lineSpacing(6)
                    .multilineTextAlignment(.leading).lineLimit(plain ? 1 : nil)
                Spacer(minLength: 0)
                if pinButton { Color.clear.frame(width: 32) }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .foregroundColor(palette.label)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.divider).frame(height: KeyStyle.hairline).padding(.horizontal, 12) }
    }
}

private enum KeyRole { case letter, function, prominent, shiftOn }

private enum KeyCapRole {
    case letter, function, prominent, shiftOn, pressedLetter, pressedFunction, pressedProminent, pressedShiftOn

    init(_ role: KeyRole) {
        switch role {
        case .letter: self = .letter
        case .function: self = .function
        case .prominent: self = .prominent
        case .shiftOn: self = .shiftOn
        }
    }

    static func pressed(_ role: KeyRole) -> KeyCapRole {
        switch role {
        case .letter: return .pressedLetter
        case .function: return .pressedFunction
        case .prominent: return .pressedProminent
        case .shiftOn: return .pressedShiftOn
        }
    }

    func color(in palette: KeyPalette) -> Color {
        switch self {
        case .letter: return palette.letter
        case .function: return palette.function
        case .prominent: return palette.returnBlue
        case .shiftOn: return .white
        case .pressedProminent: return palette.returnPressed
        case .pressedShiftOn: return palette.shiftPressed
        case .pressedLetter, .pressedFunction: return palette.pressed
        }
    }
}

/// Fills chosen from the SwiftUI color scheme, so a live appearance change redraws the keys.
struct KeyPalette {
    var tray: Color
    var letter: Color
    var function: Color
    var pressed: Color
    var shiftPressed: Color
    var label: Color
    var secondary: Color
    var divider: Color
    var returnBlue: Color
    var returnPressed: Color

    static func resolve(_ scheme: ColorScheme) -> KeyPalette {
        let dark = scheme == .dark
        return KeyPalette(
            tray: dark ? Color(rgb(0x17, 0x17, 0x17)) : Color(rgb(0xDF, 0xE0, 0xE6)),
            letter: dark ? Color(rgb(0x3D, 0x3D, 0x3D)) : .white,
            function: dark ? Color(rgb(0x3D, 0x3D, 0x3D)) : .white,
            pressed: dark ? Color(rgb(0x63, 0x63, 0x66)) : Color(rgb(0xDF, 0xE0, 0xE6)),
            shiftPressed: dark ? Color(rgb(0xD1, 0xD1, 0xD6)) : Color(rgb(0xDF, 0xE0, 0xE6)),
            label: dark ? .white : .black,
            secondary: dark ? Color(white: 0.62) : Color(white: 0.45),
            divider: dark ? Color.white.opacity(0.18) : Color.black.opacity(0.16),
            returnBlue: dark ? Color(rgb(0x0A, 0x84, 0xFF)) : Color(rgb(0x00, 0x7A, 0xFF)),
            returnPressed: dark ? Color(rgb(0x00, 0x6A, 0xD4)) : Color(rgb(0x00, 0x63, 0xCC)))
    }
}

/// The field's keyboardAppearance wins. `.default` follows the screen, including a change while the keyboard is open.
enum KeyboardChrome {
    static func resolve(keyboard: UIKeyboardAppearance, screen: UIUserInterfaceStyle) -> UIUserInterfaceStyle {
        switch keyboard {
        case .dark: return .dark
        case .light: return .light
        default: return screen == .dark ? .dark : .light
        }
    }
}

enum KeyStyle {
    /// iOS 26 system keyboard. Light keys are white on #DFE0E6. Dark keys are #3D3D3D on a #171717 tray.
    /// Letters and function keys are the same grey, with white glyphs. The engaged shift key is white
    /// with a black arrow, as on an iPhone 16 Pro Max. The fill meets the tray with no lip and no shadow.
    /// systemGray4 (#3A3A3C) is the nearest system gray and is a few points off, so the key fill stays measured.
    static let radius: CGFloat = KeyMetrics.radius
    static var hairline: CGFloat { 1 / UIScreen.main.scale }

    static let tray = dynamic(light: rgb(0xDF, 0xE0, 0xE6), dark: rgb(0x17, 0x17, 0x17))
    static let trayUI = UIColor { $0.userInterfaceStyle == .dark ? rgb(0x17, 0x17, 0x17) : rgb(0xDF, 0xE0, 0xE6) }
    static let letterFill = dynamic(light: .white, dark: rgb(0x3D, 0x3D, 0x3D))
    static let functionFill = dynamic(light: .white, dark: rgb(0x3D, 0x3D, 0x3D))
    static let pressedLetter = dynamic(light: rgb(0xDF, 0xE0, 0xE6), dark: .systemGray2)
    static let shiftOnPressed = dynamic(light: rgb(0xDF, 0xE0, 0xE6), dark: rgb(0xD1, 0xD1, 0xD6))
    static let pressedLetterUI = UIColor { $0.userInterfaceStyle == .dark ? .systemGray2 : rgb(0xDF, 0xE0, 0xE6) }
    static let label = Color(UIColor.label)
    static let secondary = Color(UIColor.secondaryLabel)
    static let divider = Color(UIColor.separator)
    static let returnBlue = Color(UIColor.systemBlue)
    static let returnPressed = dynamic(light: rgb(0x00, 0x63, 0xCC), dark: rgb(0x00, 0x6A, 0xD4))

    /// Names the emoji panel and the clipboard list already use.
    static var letterFg: Color { label }
    static var sys: Color { secondary }
    static var pressedUI: UIColor { pressedLetterUI }
    static var function: KeyFill { KeyFill() }
}

/// `KeyStyle.function.background` / `.foreground`, so the emoji bar can keep its call sites.
struct KeyFill {
    var background: Color { KeyStyle.functionFill }
    var foreground: Color { KeyStyle.label }
}

func rgb(_ r: Int, _ g: Int, _ b: Int) -> UIColor {
    UIColor(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
}

private func dynamic(light: UIColor, dark: UIColor) -> Color {
    Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
}

private extension View {
    @ViewBuilder func noScrollEdgeBlur() -> some View {
        if #available(iOS 26, *) { scrollEdgeEffectHidden() } else { self }
    }
}

extension View {
    /// Fires on touch-up unless the finger slid away. A plain Button drops fast taps in a keyboard extension.
    func onTouchUp(_ action: @escaping () -> Void) -> some View {
        contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onEnded { v in
                if abs(v.translation.width) < 30 && abs(v.translation.height) < 30 { action() }
            })
    }
}
