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
        .background(KeyStyle.tray)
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
                        .foregroundColor(KeyStyle.label)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .onTouchUp(onPaste)
                } else if let hint = model.hint, slots.isEmpty {
                    Text(hint)
                        .font(.system(size: 15))
                        .foregroundColor(KeyStyle.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                } else if !slots.isEmpty {
                    ForEach(Array(slots.enumerated()), id: \.offset) { i, slot in
                        if i > 0 { barDivider }
                        Text(slot.text)
                            .font(.system(size: 17))
                            .foregroundColor(KeyStyle.label)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                            .onTouchUp { if slot.enabled { slot.tap() } }
                    }
                } else {
                    Spacer(minLength: 0)
                }
            }
            if showClipboardButton {
                Image(systemName: model.showClipboard ? "clipboard.fill" : "clipboard")
                    .font(.system(size: 18))
                    .foregroundColor(KeyStyle.label)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .onTouchUp(onClipboard)
                    .accessibilityLabel("Clipboard")
            }
        }
        .padding(.leading, 2)
        .padding(.trailing, showClipboardButton ? 2 : 0)
        .frame(height: max(model.metrics.barHeight, 44))
    }

    private var showClipboardButton: Bool {
        model.clipboardAllowed && model.typed.isEmpty && model.englishWords.isEmpty && !model.emojiSearching
    }

    private var barDivider: some View {
        Rectangle().fill(KeyStyle.divider).frame(width: KeyStyle.hairline).padding(.vertical, 10)
    }

    private func modeButton(_ title: String, selected: Bool, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Text(title)
            .font(.system(size: title == "EN" ? 13 : 18, weight: .semibold))
            .foregroundColor(KeyStyle.label)
            .frame(width: 28, height: 28)
            .background(Circle().fill(selected ? KeyStyle.modeOn : Color.clear))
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

    private var letterFont: CGFloat { model.metrics.keyHeight >= 40 ? 25 : max(15, model.metrics.keyHeight * 0.62) }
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
                        role: on ? .letter : .function, font: symbolFont)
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
            let name = model.layout == .khmer ? "ខ្មែរ" : model.mode == "EN" ? "English" : "Khmer"
            return Look(text: name, role: .letter, font: functionFont, secondary: true)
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
                    .font(.system(size: l.font))
                    .foregroundColor(l.role == .prominent ? Color.white : (l.secondary ? KeyStyle.secondary : KeyStyle.label))
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .padding(.horizontal, 2)
            } else if let image = l.image {
                Image(systemName: image)
                    .font(.system(size: l.font, weight: .regular))
                    .foregroundColor(l.role == .prominent ? Color.white : KeyStyle.label)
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
        case .space: return "space"
        case .returnKey: return model.returnLabel
        case .dismiss: return "Hide keyboard"
        }
    }

    @ViewBuilder private func keyCap(role: KeyCapRole, radius: CGFloat) -> some View {
        let fill = role.fill
        let lip = role.lip
        let sunk = role.sunk
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(sunk ? fill : lip)
                .offset(y: sunk ? 0 : 1)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(fill)
                .padding(.bottom, sunk ? 0 : 1)
        }
    }

    private func preview(_ key: Key, width: CGFloat) -> some View {
        let h: CGFloat = 54
        let w = min(max(key.rect.width + 16, 44), 76)
        let y = max(0, key.rect.minY - h - 6)
        let x = min(max(4, key.rect.midX - w / 2), width - w - 4)
        return Text(look(key.action).text ?? "")
            .font(.system(size: 32))
            .foregroundColor(KeyStyle.label)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: w, height: h)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(KeyStyle.letterFill)
                    .shadow(color: Color.black.opacity(0.18), radius: 6, x: 0, y: 2)
            )
            .offset(x: x, y: y)
    }

    private func longPressPanel(_ p: LongPressPanel) -> some View {
        let all = p.cells.reduce(p.cells[0]) { $0.union($1) }
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(KeyStyle.letterFill)
                .shadow(color: Color.black.opacity(0.18), radius: 8, x: 0, y: 2)
                .frame(width: all.width, height: all.height)
            ForEach(p.cells.indices, id: \.self) { i in
                let label = KhmerKeys.optionLabel(for: p.options[i])
                let selected = i == model.panelSelected
                optionText(label)
                    .foregroundColor(KeyStyle.label)
                    .frame(width: p.cells[i].width - 4, height: p.cells[i].height - 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(selected ? KeyStyle.pressedLetter : Color.clear)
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
                                .foregroundColor(c.isPinned ? KeyStyle.label : KeyStyle.secondary)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel(c.isPinned ? "Unpin" : "Pin")
                    }
            }
            if model.clips.isEmpty {
                Text("Text you copy shows here for an hour").font(.system(size: 16)).foregroundColor(KeyStyle.secondary)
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
        .background(KeyStyle.letterFill)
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
        .foregroundColor(KeyStyle.label)
        .overlay(alignment: .bottom) { Rectangle().fill(KeyStyle.divider).frame(height: KeyStyle.hairline).padding(.horizontal, 12) }
    }
}

private enum KeyRole { case letter, function, prominent }

private enum KeyCapRole {
    case letter, function, prominent, pressedLetter, pressedFunction, pressedProminent

    init(_ role: KeyRole) {
        switch role {
        case .letter: self = .letter
        case .function: self = .function
        case .prominent: self = .prominent
        }
    }

    static func pressed(_ role: KeyRole) -> KeyCapRole {
        switch role {
        case .letter: return .pressedLetter
        case .function: return .pressedFunction
        case .prominent: return .pressedProminent
        }
    }

    var fill: Color {
        switch self {
        case .letter, .pressedFunction: return KeyStyle.letterFill
        case .function, .pressedLetter: return KeyStyle.functionFill
        case .prominent: return KeyStyle.returnBlue
        case .pressedProminent: return KeyStyle.returnPressed
        }
    }

    var lip: Color {
        switch self {
        case .letter: return KeyStyle.letterLip
        case .function: return KeyStyle.functionLip
        case .prominent: return KeyStyle.returnLip
        default: return fill
        }
    }

    var sunk: Bool {
        switch self {
        case .pressedLetter, .pressedFunction, .pressedProminent: return true
        default: return false
        }
    }
}

enum KeyStyle {
    /// iOS 26.5 system keyboard, from the simulator framebuffer.
    /// In light mode every key is white, including shift, delete, 123 and return. The tray is #DFE0E6.
    /// Dark letter keys are #6B6B6B and function keys #474747. A 1 pt lip is the key shadow. No borders.
    static let radius: CGFloat = KeyMetrics.radius
    static var hairline: CGFloat { 1 / UIScreen.main.scale }

    static let tray = dynamic(light: rgb(0xDF, 0xE0, 0xE6), dark: rgb(0x2C, 0x2C, 0x2E))
    static let trayUI = UIColor { $0.userInterfaceStyle == .dark ? rgb(0x2C, 0x2C, 0x2E) : rgb(0xDF, 0xE0, 0xE6) }
    static let letterFill = dynamic(light: .white, dark: rgb(0x6B, 0x6B, 0x6B))
    static let functionFill = dynamic(light: .white, dark: rgb(0x47, 0x47, 0x47))
    /// The mode chip. Light keys are white, so the chip keeps a gray of its own.
    static let modeOn = dynamic(light: rgb(0xD1, 0xD3, 0xD9), dark: rgb(0x47, 0x47, 0x47))
    static let letterLip = dynamic(light: rgb(0x8E, 0x90, 0x96), dark: rgb(0x1C, 0x1C, 0x1E))
    static let functionLip = dynamic(light: rgb(0x8E, 0x90, 0x96), dark: rgb(0x1C, 0x1C, 0x1E))
    static let pressedLetter = dynamic(light: rgb(0xDF, 0xE0, 0xE6), dark: rgb(0x8E, 0x8E, 0x93))
    static let pressedLetterUI = UIColor { $0.userInterfaceStyle == .dark ? rgb(0x8E, 0x8E, 0x93) : rgb(0xDF, 0xE0, 0xE6) }
    static let label = dynamic(light: .black, dark: .white)
    static let secondary = dynamic(light: UIColor.black.withAlphaComponent(0.45), dark: UIColor.white.withAlphaComponent(0.55))
    static let divider = dynamic(light: UIColor.black.withAlphaComponent(0.18), dark: UIColor.white.withAlphaComponent(0.2))
    static let returnBlue = dynamic(light: rgb(0x00, 0x7A, 0xFF), dark: rgb(0x0A, 0x84, 0xFF))
    static let returnPressed = dynamic(light: rgb(0x00, 0x63, 0xCC), dark: rgb(0x00, 0x6A, 0xD4))
    static let returnLip = dynamic(light: rgb(0x00, 0x5A, 0xB8), dark: rgb(0x00, 0x4E, 0x9A))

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

private func rgb(_ r: Int, _ g: Int, _ b: Int) -> UIColor {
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
