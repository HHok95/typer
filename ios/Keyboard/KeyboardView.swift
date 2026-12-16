import SwiftUI
import UIKit

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel
    let onCandidate: (Int) -> Void
    let onLatin: () -> Void
    let onEnglishWord: (Int) -> Void
    let onEnglish: () -> Void
    let onKhmerScript: () -> Void
    let onClipboard: () -> Void
    let onPaste: () -> Void
    let onClip: (String) -> Void
    let onClearClips: () -> Void
    let onPinClip: (Clip) -> Void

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
                suggestionBar(width: width)
                    .padding(.top, model.metrics.topClearance)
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
                    if model.showAll && !model.typed.isEmpty && !model.suggestions.isEmpty { suggestionList(width: width) }
                    ForEach(keys.filter { isPreviewed($0) }, id: \.action) { key in preview(key, width: width) }
                    if let p = model.panel { longPressPanel(p) }
                }
                .id("\(model.layout)\(model.page)\(model.form)")
                .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
        }
        .background(usesSystemTray ? Color.clear : palette.tray)
        .ignoresSafeArea()
    }

    // MARK: suggestion bar

    private var pasteLabel: String? {
        if model.showClipboard { return nil }
        if let fresh = model.fresh { return fresh }
        if model.freshPending { return "Paste" }
        return nil
    }

    /// `SuggestionBar.slots` is the order. Typing widths come from the same measurements.
    private func suggestionBar(width: CGFloat) -> some View {
        let barH = model.metrics.barHeight + model.metrics.barGap
        let typing = !model.typed.isEmpty && !model.suggestions.isEmpty
        let listOpen = typing && model.showAll
        let quoted = "\u{201C}\(model.typed)\u{201D}"
        let top = model.suggestions.first ?? ""
        let second = model.suggestions.count > 1 ? model.suggestions[1] : ""
        let size = SuggestionBar.candidatePointSize
        let chip = textWidth("\(model.suggestions.count)", size: size) + 4 + 12 + SuggestionBar.cellPadding * 2
        let quotedW = textWidth(quoted, size: size)
        let topW = textWidth(top, size: size)
        let secondW = textWidth(second, size: size)
        let pieces = SuggestionBar.slots(
            typed: !model.typed.isEmpty,
            suggestionCount: model.suggestions.count,
            paste: pasteLabel != nil,
            hint: model.hint != nil,
            clipboard: showClipboardButton,
            barWidth: width,
            chip: chip,
            quoted: quotedW,
            top: topW,
            second: secondW,
            divider: KeyStyle.hairline,
            listOpen: listOpen)
        let frames: [SlotFrame] = listOpen
            ? SuggestionBar.openFrames(barWidth: width, chip: chip, divider: KeyStyle.hairline)
            : (typing ? SuggestionBar.typingFrames(
                barWidth: width, chip: chip, quoted: quotedW, top: topW, second: secondW,
                divider: KeyStyle.hairline, hasSecond: model.suggestions.count > 1) : [])
        let widths = Dictionary(uniqueKeysWithValues: frames.map { ($0.slot, $0.width) })
        return HStack(spacing: 0) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { i, slot in
                if i > 0, SuggestionBar.showsDivider(between: pieces[i - 1], and: slot) {
                    barDivider
                }
                barSlot(slot, width: widths[slot])
            }
        }
        .frame(width: width, height: barH, alignment: .leading)
    }

    private func textWidth(_ text: String, size: CGFloat) -> CGFloat {
        let font = UIFont.systemFont(ofSize: size, weight: .regular)
        return ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }

    @ViewBuilder private func barSlot(_ slot: BarSlot, width: CGFloat?) -> some View {
        if let width {
            slotBody(slot)
                .frame(width: width, height: model.metrics.barHeight + model.metrics.barGap, alignment: .center)
                .layoutPriority(slot == .topCandidate ? 1 : 0)
                .clipped()
                .keyboardMark(KeyboardMarkKey.name(slot))
        } else {
            slotBody(slot)
                .keyboardMark(KeyboardMarkKey.name(slot))
        }
    }

    @ViewBuilder private func slotBody(_ slot: BarSlot) -> some View {
        switch slot {
        case .englishToggle:
            modeButton("EN", selected: model.layout == .sing && model.mode == "EN", enabled: model.canToggle, onEnglish)
                .accessibilityLabel("English")
        case .khmerToggle:
            modeButton("ក", selected: model.layout == .khmer, enabled: model.canSwitch, onKhmerScript)
                .accessibilityLabel("Khmer letters")
        case .topCandidate:
            let item = candidateItem(slot)
            HStack(spacing: 0) {
                Spacer(minLength: SuggestionBar.cellPadding)
                Text(item.text)
                    .font(.system(size: SuggestionBar.candidatePointSize))
                    .foregroundColor(palette.label)
                    .lineLimit(1)
                    .multilineTextAlignment(.center)
                Spacer(minLength: SuggestionBar.cellPadding)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("suggestion-slot-1")
            .accessibilityLabel(item.text)
            .onTouchUp { if item.enabled { item.action() } }
        case .secondCandidate, .quotedInput:
            let item = candidateItem(slot)
            Text(item.text)
                .font(.system(size: SuggestionBar.candidatePointSize))
                .foregroundColor(palette.label)
                .lineLimit(1)
                .truncationMode(slot == .quotedInput ? .middle : .tail)
                .padding(.horizontal, SuggestionBar.cellPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityIdentifier(slot == .quotedInput ? "suggestion-quoted" : "suggestion-slot-2")
                .onTouchUp { if item.enabled { item.action() } }
        case .count:
            suggestionCountButton
        case .clipboard:
            clipboardButton
        case .hint:
            Text(model.hint ?? "")
                .font(.system(size: 15))
                .foregroundColor(palette.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, SuggestionBar.cellPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        case .paste:
            Text(oneLine(pasteLabel ?? ""))
                .font(.system(size: 17))
                .foregroundColor(palette.label)
                .lineLimit(1)
                .padding(.horizontal, SuggestionBar.cellPadding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTouchUp(onPaste)
        case .resting:
            Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// The second candidate, the top candidate, then the quoted text. English words use the same three places.
    private func candidateItem(_ slot: BarSlot) -> (text: String, enabled: Bool, action: () -> Void) {
        if !model.typed.isEmpty {
            let s = model.suggestions
            switch slot {
            case .secondCandidate:
                return (s.count > 1 ? s[1] : "", s.count > 1, { onCandidate(1) })
            case .topCandidate:
                return (s.first ?? model.typed, true, { s.isEmpty ? onLatin() : onCandidate(0) })
            default:
                return ("\u{201C}\(model.typed)\u{201D}", true, onLatin)
            }
        }
        let w = model.englishWords
        switch slot {
        case .secondCandidate:
            return (w.count > 2 ? w[2] : "", w.count > 2, { onEnglishWord(2) })
        case .topCandidate:
            return (w.count > 1 ? w[1] : "", w.count > 1, { onEnglishWord(1) })
        default:
            let word = w.first ?? ""
            return (word.isEmpty ? "" : "\u{201C}\(word)\u{201D}", !word.isEmpty, { onEnglishWord(0) })
        }
    }

    /// The number, then chevron.down, or chevron.up while the card is open. No fill.
    /// The whole chip is the hit area, at least 48 by 44 pt.
    private var suggestionCountButton: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text("\(model.suggestions.count)")
                .font(.system(size: 17, weight: .regular).monospacedDigit())
                .foregroundColor(palette.label)
            Image(systemName: model.showAll ? "chevron.up" : "chevron.down")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(palette.chevron)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
        }
        .padding(.horizontal, SuggestionBar.cellPadding)
        .frame(minWidth: SuggestionBar.chipMinWidth, minHeight: SuggestionBar.chipMinHeight, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTouchUp {
            model.showAll.toggle()
            model.listOffset = 0
        }
        .accessibilityIdentifier("suggestion-count")
        .accessibilityLabel("\(model.suggestions.count) suggestions")
    }

    private var clipboardButton: some View {
        Image(systemName: "doc.on.clipboard")
            .font(.system(size: 17, weight: .regular))
            .foregroundColor(palette.label)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .onTouchUp(onClipboard)
            .accessibilityLabel("Clipboard")
    }

    /// A 154 pt card under the chip. Three rows show, and the top half of the fourth. The touch layer scrolls and picks.
    /// A tap outside the card closes it and does not type.
    private func suggestionList(width: CGFloat) -> some View {
        let frame = SuggestionList.frame(metrics: model.metrics, keyboardHeight: model.height, width: width)
        return VStack(spacing: 0) {
            ForEach(Array(model.suggestions.enumerated()), id: \.offset) { i, word in
                suggestionRow(word, number: i + 1, primary: i == 0, separator: i < model.suggestions.count - 1)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .offset(y: -model.listOffset)
        .frame(width: frame.width, height: frame.height, alignment: .top)
        .background(palette.letter)
        .clipShape(RoundedRectangle(cornerRadius: SuggestionList.cornerRadius, style: .continuous))
        .shadow(color: palette.cardShadow, radius: 8, y: 3)
        .offset(x: frame.minX, y: frame.minY)
        .keyboardMark(KeyboardMarkKey.list)
    }

    private func suggestionRow(_ word: String, number: Int, primary: Bool, separator: Bool) -> some View {
        HStack(spacing: 10) {
            Text("\(number)")
                .font(.system(size: 15, weight: .semibold).monospacedDigit())
                .foregroundColor(palette.secondary)
                .frame(width: 22, alignment: .trailing)
            Text(word)
                .font(.system(size: 20, weight: primary ? .semibold : .regular))
                .foregroundColor(palette.label)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: SuggestionList.rowHeight, maxHeight: SuggestionList.rowHeight, alignment: .leading)
        .background(primary ? palette.rowHighlight : Color.clear)
        .overlay(alignment: .bottom) {
            if separator {
                Rectangle().fill(palette.divider).frame(height: KeyStyle.hairline)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("suggestion-row-\(number)")
        .accessibilityLabel("\(number), \(word)")
        .accessibilityAddTraits(.isButton)
    }

    private var showClipboardButton: Bool {
        model.clipboardAllowed && model.typed.isEmpty && model.englishWords.isEmpty
    }

    private var barDivider: some View {
        Rectangle()
            .fill(palette.barRule)
            .frame(width: KeyStyle.hairline, height: SuggestionBar.dividerLength)
    }

    private func modeButton(_ title: String, selected: Bool, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Text(title)
            .font(.system(size: 16, weight: selected ? .semibold : .regular))
            .foregroundColor(selected ? palette.label : palette.secondary)
            .frame(width: 44, height: 44)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(palette.modeFill)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 6)
                }
            }
            .contentShape(Rectangle())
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
            return Look(text: model.page == .letters ? "123" : "ABC", font: functionFont)
        case .backspace:
            return Look(image: "delete.left", font: symbolFont)
        case .globe:
            return Look(image: "globe", font: symbolFont)
        case .space:
            return Look(role: .letter)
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
        Text(label).font(.system(size: label.count > 1 ? 12 : 26)).lineLimit(1).minimumScaleFactor(0.5)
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
    /// Row lines on a key-colored panel. A translucent line stays visible on white and on #3D3D3D.
    var divider: Color
    /// The suggestion bar rules, sampled on the iPhone 16e tray. #CDCED5 in light, #323234 in dark.
    var barRule: Color
    /// The chip chevron. #8A8A8E in light, #98989F in dark.
    var chevron: Color
    /// The active EN or ក toggle. White in light, #3A3A3C in dark.
    var modeFill: Color
    /// The first row of the suggestion card.
    var rowHighlight: Color
    var cardShadow: Color
    var returnBlue: Color
    var returnPressed: Color

    static func resolve(_ scheme: ColorScheme) -> KeyPalette {
        let dark = scheme == .dark
        // Sampled from the iOS 26 system keyboard on iPhone 16e (system-light-rest, system-dark-rest).
        // Keys and the tray already matched those shots. The bar rules are the measured lines.
        return KeyPalette(
            tray: dark ? Color(rgb(0x17, 0x17, 0x17)) : Color(rgb(0xDF, 0xE0, 0xE6)),
            letter: dark ? Color(rgb(0x3D, 0x3D, 0x3D)) : .white,
            function: dark ? Color(rgb(0x3D, 0x3D, 0x3D)) : .white,
            pressed: dark ? Color(rgb(0x63, 0x63, 0x66)) : Color(rgb(0xDF, 0xE0, 0xE6)),
            shiftPressed: dark ? Color(rgb(0xD1, 0xD1, 0xD6)) : Color(rgb(0xDF, 0xE0, 0xE6)),
            label: dark ? .white : .black,
            secondary: dark ? Color(white: 0.62) : Color(white: 0.45),
            divider: dark ? Color.white.opacity(0.18) : Color.black.opacity(0.16),
            barRule: dark ? Color(rgb(0x32, 0x32, 0x34)) : Color(rgb(0xCD, 0xCE, 0xD5)),
            chevron: dark ? Color(rgb(0x98, 0x98, 0x9F)) : Color(rgb(0x8A, 0x8A, 0x8E)),
            modeFill: dark ? Color(rgb(0x3A, 0x3A, 0x3C)) : .white,
            rowHighlight: dark ? Color.white.opacity(0.14) : Color(rgb(0xDF, 0xE0, 0xE6)),
            cardShadow: Color.black.opacity(dark ? 0.45 : 0.16),
            returnBlue: dark ? Color(rgb(0x0A, 0x84, 0xFF)) : Color(rgb(0x00, 0x7A, 0xFF)),
            returnPressed: dark ? Color(rgb(0x00, 0x6A, 0xD4)) : Color(rgb(0x00, 0x63, 0xCC)))
    }
}

/// The field's keyboardAppearance wins. `.default` follows the view's trait, including a change while the keyboard is open.
enum KeyboardChrome {
    static func resolve(keyboard: UIKeyboardAppearance, trait: UIUserInterfaceStyle) -> UIUserInterfaceStyle {
        switch keyboard {
        case .dark: return .dark
        case .light: return .light
        default: return trait
        }
    }
}

enum KeyStyle {
    /// iOS 26 system keyboard, sampled on iPhone 16e. Light keys are white on #DFE0E6.
    /// Dark keys are #3D3D3D on #171717. The bar rules are #CDCED5 and #323234, 24 pt tall.
    /// Letters and function keys are the same grey, with white glyphs. The engaged shift key is white
    /// with a black arrow, as on an iPhone 16 Pro Max. The fill meets the tray with no lip and no shadow.
    /// systemGray4 (#3A3A3C) is the nearest system gray and is a few points off, so the key fill stays measured.
    static let radius: CGFloat = KeyMetrics.radius
    static var hairline: CGFloat { 1 / UIScreen.main.scale }

    static let tray = dynamic(light: rgb(0xDF, 0xE0, 0xE6), dark: rgb(0x17, 0x17, 0x17))
    static let trayUI = UIColor { $0.userInterfaceStyle == .dark ? rgb(0x17, 0x17, 0x17) : rgb(0xDF, 0xE0, 0xE6) }
    static let letterFill = dynamic(light: .white, dark: rgb(0x3D, 0x3D, 0x3D))
    static let pressedLetter = dynamic(light: rgb(0xDF, 0xE0, 0xE6), dark: .systemGray2)
    static let shiftOnPressed = dynamic(light: rgb(0xDF, 0xE0, 0xE6), dark: rgb(0xD1, 0xD1, 0xD6))
    static let label = Color(UIColor.label)
    static let secondary = Color(UIColor.secondaryLabel)
    static let divider = Color(UIColor.separator)
    static let returnBlue = Color(UIColor.systemBlue)
    static let returnPressed = dynamic(light: rgb(0x00, 0x63, 0xCC), dark: rgb(0x00, 0x6A, 0xD4))
}

/// Bounds of the bar controls and the open candidate card, in the keyboard view.
/// The onboarding tour hangs its ring on these, so the ring follows the real layout.
struct KeyboardMark: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

enum KeyboardMarkKey {
    static let english = "english"
    static let khmer = "khmer"
    static let top = "top"
    static let count = "count"
    static let list = "list"

    static func name(_ slot: BarSlot) -> String? {
        switch slot {
        case .englishToggle: return english
        case .khmerToggle: return khmer
        case .topCandidate: return top
        case .count: return count
        default: return nil
        }
    }
}

private extension View {
    func keyboardMark(_ name: String?) -> some View {
        anchorPreference(key: KeyboardMark.self, value: .bounds) { anchor in
            guard let name else { return [:] }
            return [name: anchor]
        }
    }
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
