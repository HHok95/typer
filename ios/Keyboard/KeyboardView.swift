import SwiftUI

struct KeyboardView: View {
    @ObservedObject var model: KeyboardModel
    let onCandidate: (Int) -> Void
    let onLatin: () -> Void
    let onEnglishWord: (Int) -> Void
    let onSlot: () -> Void
    let onEmoji: (String) -> Void
    let onClip: (String) -> Void
    let onClearClips: () -> Void
    let onPinClip: (Clip) -> Void  // pins, or unpins when already Pinned
    let onHold: (EmojiHold) -> Void
    let onSearch: () -> Void
    let onGlobe: () -> Void
    let onLetters: () -> Void
    let onDelete: () -> Void

    private let margin = KeyLayout.margin
    private let keyHeight = KeyLayout.keyHeight
    private let rowGap = KeyLayout.rowGap

    /// Keys are drawn only; the UIKit TouchLayer above this view takes every touch on them (see TouchLayer).
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                if model.showEmoji && !model.emojiSearching {
                    EmojiPanel(sections: model.emojiSections, onPick: onEmoji, tones: model.emojiTones, display: model.emojiDisplay, onHold: onHold, onSearch: onSearch,
                               globe: model.needsGlobe, onGlobe: onGlobe, onLetters: onLetters, onDelete: onDelete)
                        .frame(height: model.height)
                    if let p = model.panel { longPressPanel(p) }  // an emoji's skin tones
                } else if model.showAll && !model.typed.isEmpty {
                    VStack(spacing: 0) {
                        candidateBar
                        Spacer().frame(height: 6)
                        panel.frame(height: 4 * keyHeight + 3 * rowGap)
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, KeyLayout.barTop)
                } else {
                    if model.emojiSearching {
                        EmojiSearchBar(query: model.emojiQuery, results: model.emojiResults, onPick: onEmoji)
                            .padding(.horizontal, margin).padding(.top, KeyLayout.barTop)
                    } else if !model.typed.isEmpty {
                        candidateBar.padding(.horizontal, margin).padding(.top, KeyLayout.barTop)
                    } else if !model.englishWords.isEmpty {
                        englishBar.padding(.horizontal, margin).padding(.top, KeyLayout.barTop).opacity(model.trackpad ? 0 : 1)
                    }
                    if model.showClipboard { clipboardPanel.padding(.horizontal, margin).offset(y: KeyLayout.rowsTop) }
                    let keys = model.keys(width: geo.size.width)
                    ZStack(alignment: .topLeading) {
                        ForEach(keys, id: \.action) { key in
                            keyView(key).frame(width: key.rect.width, height: key.rect.height)
                                .offset(x: key.rect.minX, y: key.rect.minY)
                        }
                        ForEach(keys.filter(isPreviewed), id: \.action) { key in preview(key) }
                        if let p = model.panel { longPressPanel(p) }
                    }
                    .id("\(model.layout)\(model.page)")  // a new grid per layout and page: a user saw the Khmer grid left behind the Latin one
                    .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topLeading) { tipOverlay(keys: model.keys(width: geo.size.width), width: geo.size.width) }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
        }
        .background(KeyStyle.tray)
        .ignoresSafeArea()
    }

    // MARK: coach mark

    /// The ring on what `model.tip` points at; its bubble is in TipStrip, above the keyboard's own top.
    @ViewBuilder private func tipOverlay(keys: [Key], width: CGFloat) -> some View {
        if let tip = model.tip, let target = Self.tipTarget(tip, keys: keys, width: width) {
            RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular).stroke(KeyStyle.mode.background, lineWidth: 2)
                .frame(width: target.width, height: target.height).offset(x: target.minX, y: target.minY)
                .allowsHitTesting(false)
            .transition(.opacity)
        }
    }

    static func tipTarget(_ tip: Tip, keys: [Key], width: CGFloat) -> CGRect? {
        let margin = KeyLayout.margin, barY = KeyLayout.barTop + 2, slot = KeyLayout.slotWidth, countX = width - margin - 2 * slot - 6
        switch tip {
        case .pick: return CGRect(x: margin, y: barY, width: countX - 6 - margin, height: 36)
        case .list: return CGRect(x: countX, y: barY, width: slot, height: 36)
        case .layout: return keys.first { $0.action == .slot }?.rect
        case .mode: return keys.first { $0.action == .mode }?.rect
        }
    }

    // MARK: keys

    private struct Look { var text: String? = nil; var image: String? = nil; var style = KeyStyle.function; var fontSize: CGFloat = 22; var label: String? = nil }

    private func look(_ a: KeyAction) -> Look {
        switch a {
        // iOS draws ◌ under a bare combining mark itself. Khmer keys (12 a row) a bit smaller; text shrinks to fit.
        case .char(let c): return Look(text: c, style: .letter, fontSize: model.layout == .khmer && model.page == .letters ? 24 : 26)
        case .punct(let p): return Look(text: p, fontSize: 23)
        case .shift:
            return Look(image: model.shift == .lock ? "capslock.fill" : model.shift == .once ? "shift.fill" : "shift",
                        style: model.shift == .off ? .function : .letter)
        case .symbols: return Look(text: model.page == .numbers ? "#+=" : "123", fontSize: 16)
        case .page: return Look(text: model.emojiSearching ? "ABC" : model.page == .letters ? "123" : model.layout == .khmer ? "កខគ" : "ABC", fontSize: 16)
        case .emoji: return Look(image: "face.smiling")
        case .clipboard: return Look(image: "clipboard", style: model.showClipboard ? .mode : .switcher, label: "Clipboard")  // a utility key like the layout switch; filled while its panel is open
        case .fresh: return Look(image: "clipboard", style: .letter, label: "Paste \(model.fresh ?? "")")  // drawn in keyView: icon and text
        case .backspace: return Look(image: "delete.left")
        case .globe: return Look(image: "globe")
        case .mode: return Look(text: model.mode, style: .mode, fontSize: 16)
        case .space: return Look(style: .letter)  // blank, as on iOS
        case .returnKey where model.emojiSearching: return Look(text: "done", fontSize: 16)
        case .returnKey where !model.returnProminent: return Look(image: "return.left")  // plain return: the arrow, as on iOS
        case .returnKey: return Look(text: model.returnLabel, style: .prominent, fontSize: 16)  // go, search, send: named
        case .slot: return Look(text: model.slotLabel, style: .switcher, fontSize: 16)  // the layout switch, unlike the punctuation
        }
    }

    private func isPressed(_ key: Key) -> Bool { model.pressed.contains { $0.action == key.action } }
    private func isPreviewed(_ key: Key) -> Bool {
        if case .char = key.action { return isPressed(key) }
        return false
    }

    private func keyView(_ key: Key) -> some View {
        let l = look(key.action)
        let previewed = isPreviewed(key)
        let bar = key.action == .fresh
        let fill = isPressed(key) && !previewed ? KeyStyle.pressed : bar ? Color.clear : l.style.background
        return Group {
            if key.action == .fresh {
                HStack(spacing: 6) {
                    Image(systemName: "clipboard").font(.system(size: 16))
                    Text(model.fresh == nil ? "Paste" : (model.fresh ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")).font(.system(size: 16)).lineLimit(1).truncationMode(.tail)
                }
                .foregroundColor(l.style.foreground).padding(.horizontal, 8)
                .accessibilityElement(children: .ignore).accessibilityLabel(l.label ?? "")
            } else if let text = l.text {
                Text(text).font(.system(size: l.fontSize)).foregroundColor(l.style.foreground)
                    .lineLimit(1).minimumScaleFactor(0.4).padding(.horizontal, 2)  // shrinks to fit: េះ draws as េ◌◌ះ
            } else if let image = l.image {
                let icon = Image(systemName: image).font(.system(size: 18)).foregroundColor(l.style.foreground)
                if let label = l.label { icon.accessibilityLabel(label) } else { icon }
            }
            else { Color.clear }  // a blank key (space) still needs a view to draw its background on
        }
        .opacity(model.trackpad ? 0 : 1)  // the trackpad blanks the labels, not the key shapes
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(fill)
        .clipShape(RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular))
        .opacity(model.trackpad ? 0.6 : 1)
        .overlay {  // the Fresh clip reads like an iOS QuickType suggestion: plain text between thin dividers
            if bar {
                HStack { divider; Spacer(); divider }
            } else {
                KeyBorder(style: l.style)
            }
        }
        .opacity(key.action == .mode && !model.canToggle || key.action == .slot && model.layoutForced ? 0.4 : 1)  // dimmed when the mode is forced (password, email, number) or a Phrase is open
    }

    private var divider: some View { Rectangle().fill(KeyStyle.bevel).frame(width: KeyStyle.hairline).padding(.vertical, 8) }

    /// The character above the finger.
    private func preview(_ key: Key) -> some View {
        Text(look(key.action).text ?? "").font(.system(size: 36)).foregroundColor(KeyStyle.letterFg)
            .lineLimit(1).minimumScaleFactor(0.5)  // wide Khmer letters (ឈ ឡ ញ) shrink instead of clipping
            .frame(width: key.rect.width + 6, height: 52)
            .background(RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular).fill(KeyStyle.popup))
            .overlay(RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular).strokeBorder(KeyStyle.bevel, lineWidth: KeyStyle.hairline))
            .offset(x: key.rect.minX - 3, y: key.rect.minY - 46)
    }

    /// The held key's options; the highlighted one types on release.
    private func longPressPanel(_ p: LongPressPanel) -> some View {
        let all = p.cells.reduce(p.cells[0]) { $0.union($1) }
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular).fill(KeyStyle.popup)
                .overlay(RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular).strokeBorder(KeyStyle.bevel, lineWidth: KeyStyle.hairline))
                .frame(width: all.width, height: all.height)
            ForEach(p.cells.indices, id: \.self) { i in
                let label = KhmerKeys.optionLabel(for: p.options[i])
                let selected = i == model.panelSelected
                optionText(label)
                    .foregroundColor(selected ? KeyStyle.mode.foreground : KeyStyle.letterFg)
                    .frame(width: p.cells[i].width, height: p.cells[i].height)
                    .background(selected ? RoundedRectangle(cornerRadius: KeyStyle.selectedRadius, style: .circular).fill(KeyStyle.mode.background) : nil)
                    .offset(x: p.cells[i].minX - all.minX, y: 0)
            }
        }
        .offset(x: all.minX, y: all.minY)
    }

    /// A Khmer option at 26 pt (ZWJ, ZWNJ labels small); an emoji drawn at EmojiCellView.drawSize and scaled to
    /// 26 pt, so it caches the small strike (see EmojiCellView).
    @ViewBuilder private func optionText(_ label: String) -> some View {
        if label.unicodeScalars.contains(where: { $0.properties.isEmojiPresentation }) {
            Text(label).font(.system(size: EmojiCellView.drawSize)).scaleEffect(26 / EmojiCellView.drawSize)
        } else {
            Text(label).font(.system(size: label.count > 1 ? 12 : 26)).lineLimit(1).minimumScaleFactor(0.5)
        }
    }

    // MARK: candidate bar

    private var candidateBar: some View {
        HStack(spacing: 6) {
            if !model.typed.isEmpty {  // idle: the punctuation keys are drawn with the rest (KeyLayout)
                // only the first Suggestion; head-truncated so the end, where the user types, stays visible
                Text(model.suggestions.first ?? model.typed)
                    .font(.system(size: 18, weight: .bold))
                    .lineLimit(1).truncationMode(.head)
                    .padding(.horizontal, 10)
                    .foregroundColor(KeyStyle.mode.foreground)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .background(KeyStyle.mode.background)
                    .clipShape(RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular))
                    .onTouchUp { onCandidate(0) }
                barButton(HStack(spacing: 3) {  // how many Suggestions the panel holds
                    Text("\(model.suggestions.count)").font(.system(size: 16, weight: .semibold))
                    Image(systemName: model.showAll ? "chevron.up" : "chevron.down").font(.system(size: 13, weight: .bold))
                }) { model.showAll.toggle(); if model.showAll { model.tipDone(.list) } }
                slot  // abc: keep the Latin
            }
        }
        .frame(height: 40)
    }

    /// English mode, same order as the Khmer bar: the best word in accentText, the next, then what you typed (in quotes).
    private var englishBar: some View {
        let w = model.englishWords
        let order = Array(w.indices.dropFirst()) + [0]
        // like iOS QuickType: plain words between thin dividers; the best one in accentText
        return HStack(spacing: 0) {
            ForEach(Array(order.enumerated()), id: \.element) { n, i in
                if n > 0 { divider.frame(height: 36) }
                Text(i == 0 ? "\u{201C}\(w[0])\u{201D}" : w[i])
                    .font(.system(size: 17, weight: i == 1 ? .semibold : .regular))
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .foregroundColor(i == 1 ? KeyStyle.accentText : KeyStyle.sys)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .contentShape(Rectangle())
                    .onTouchUp { onEnglishWord(i) }
            }
            slot.padding(.leading, 6)
        }
        .frame(height: 40)
    }

    /// The bar's rightmost slot when the bar is drawn here; the idle punctuation bar draws it as a key (KeyLayout).
    private var slot: some View {
        // while composing it is keep-Latin, styled like the chevron; only the layout switch gets the switcher look
        barButton(Text(model.slotLabel).font(.system(size: 16, weight: .semibold)), style: model.typed.isEmpty ? .switcher : .function, onSlot)
    }

    /// A bar button with a full-height hit area that, like the keys, fires on touch-up.
    private func barButton<Label: View>(_ label: Label, style: KeyStyle = .function, _ action: @escaping () -> Void) -> some View {
        label.foregroundColor(style.foreground)
            .frame(width: KeyLayout.slotWidth, height: 36)
            .background(style.background)
            .clipShape(RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular))
            .overlay { KeyBorder(style: style) }
            .onTouchUp(action)
    }

    // MARK: all-Suggestions panel

    private var panel: some View {
        scrollPanel {
            ForEach(Array(model.suggestions.enumerated()), id: \.offset) { i, s in
                panelRow(AttributedString(s), number: i + 1, bold: i == 0) {
                    model.showAll = false
                    onCandidate(i)
                }
            }
            panelRow(AttributedString(model.typed), tag: "abc") {
                model.showAll = false
                onLatin()
            }
        }
    }

    /// The Clipboard panel: one line per Clip, newest first, then Clear all; or a note while there are none.
    private var clipboardPanel: some View {
        scrollPanel {
            ForEach(Array(model.clips.enumerated()), id: \.offset) { _, c in
                panelRow(AttributedString(c.line), plain: true, pinButton: true) { onClip(c.text) }
                    .overlay(alignment: .trailing) {  // on top of the row, so its taps pin instead of paste
                        Button { onPinClip(c) } label: {
                            Image(systemName: c.isPinned ? "pin.fill" : "pin").font(.system(size: 16))
                                .foregroundColor(c.isPinned ? KeyStyle.letterFg : KeyStyle.sys)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .accessibilityLabel(c.isPinned ? "Unpin" : "Pin")
                    }
            }
            if model.clips.isEmpty {
                Text("Text you copy shows here for an hour").font(.system(size: 16)).foregroundColor(KeyStyle.sys)
                    .multilineTextAlignment(.center).padding(.horizontal, 12).padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
            } else if model.clips.contains(where: { !$0.isPinned }) {
                Button(action: onClearClips) {  // an action, not a Clip: red and centred, like iOS's destructive buttons
                    Text("Clear all").font(.system(size: 17, weight: .semibold)).foregroundColor(KeyStyle.letterFg)
                        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }
            }
        }
        .frame(height: model.height - KeyLayout.rowsTop - 4)
    }

    private func scrollPanel<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        ScrollView {
            VStack(spacing: 0) { rows() }
        }
        .contentMargins(.vertical, 4, for: .scrollContent)
        .noScrollEdgeBlur()
        .background(KeyStyle.popup)
        .clipShape(RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular))
        .overlay(RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular).strokeBorder(KeyStyle.bevel, lineWidth: KeyStyle.hairline))
    }

    private func panelRow(_ text: AttributedString, number: Int? = nil, bold: Bool = false, tag: String? = nil,
                          plain: Bool = false, pinButton: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if !plain {  // a Clip row is one line with no number column
                    Text(number.map(String.init) ?? "").font(.system(size: 14, weight: .semibold).monospacedDigit())
                        .foregroundColor(KeyStyle.sys).frame(width: 20, alignment: .trailing)  // the abc row keeps the space, so text lines up
                }
                Text(text).font(.system(size: 20, weight: bold ? .bold : .regular)).lineSpacing(6)
                    .multilineTextAlignment(.leading).lineLimit(plain ? 1 : nil)  // tail ellipsis
                Spacer(minLength: 0)
                if pinButton { Color.clear.frame(width: 32) }  // room for the pin button laid over the row
                if let tag {
                    Text(tag).font(.system(size: 12)).foregroundColor(KeyStyle.sys)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(KeyStyle.function.background)
                        .clipShape(RoundedRectangle(cornerRadius: KeyStyle.selectedRadius, style: .circular))
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .foregroundColor(KeyStyle.letterFg)
        .overlay(alignment: .bottom) { Divider().padding(.horizontal, 12) }
    }
}

enum KeyStyle {
    case letter, function, prominent, mode, switcher
    /// Letter keys, function keys, the suggestion pill, bar buttons, the long-press popup, the preview bubble, and panels.
    static let radius: CGFloat = 3.5
    /// Selected cell inside a long-press popup.
    static let selectedRadius: CGFloat = 2
    static var hairline: CGFloat { 1 / UIScreen.main.scale }

    static let tray = dynamic(light: rgb(0xF7, 0xF7, 0xF7), dark: rgb(0x0D, 0x0D, 0x0D))
    static let trayUI = UIColor { $0.userInterfaceStyle == .dark ? rgb(0x0D, 0x0D, 0x0D) : rgb(0xF7, 0xF7, 0xF7) }
    static let pressed = dynamic(light: rgb(0xDC, 0xDC, 0xDC), dark: rgb(0x2E, 0x2E, 0x2E))
    static let pressedUI = UIColor { $0.userInterfaceStyle == .dark ? rgb(0x2E, 0x2E, 0x2E) : rgb(0xDC, 0xDC, 0xDC) }
    static let bevel = dynamic(light: rgb(0xD4, 0xD4, 0xD4), dark: rgb(0x2E, 0x2E, 0x2E))
    static let letterFg = dynamic(light: rgb(0x0A, 0x0A, 0x0A), dark: rgb(0xF5, 0xF5, 0xF5))
    static let switcherFg = dynamic(light: rgb(0x0A, 0x0A, 0x0A), dark: rgb(0xF5, 0xF5, 0xF5))
    static let accentText = dynamic(light: rgb(0x0A, 0x0A, 0x0A), dark: rgb(0xF5, 0xF5, 0xF5))
    static let popup = dynamic(light: rgb(0xFF, 0xFF, 0xFF), dark: rgb(0x16, 0x16, 0x16))
    static let sys = dynamic(light: rgb(0x5C, 0x5C, 0x5C), dark: rgb(0x9A, 0x9A, 0x9A))
}

/// Flat 1px inset hairline on letter and function keys. Outlined secondary keys use a 1.5pt `switcherFg` stroke.
/// Mode, prominent, and the suggestion pill have no border.
struct KeyBorder: View {
    var style: KeyStyle
    var radius: CGFloat = KeyStyle.radius
    var body: some View {
        switch style {
        case .switcher:
            RoundedRectangle(cornerRadius: radius, style: .circular)
                .strokeBorder(KeyStyle.switcherFg, lineWidth: 1.5)
        case .letter, .function:
            RoundedRectangle(cornerRadius: radius, style: .circular)
                .strokeBorder(KeyStyle.bevel, lineWidth: KeyStyle.hairline)
        case .mode, .prominent:
            EmptyView()
        }
    }
}

private func rgb(_ r: Int, _ g: Int, _ b: Int) -> UIColor {
    UIColor(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
}

private func dynamic(light: UIColor, dark: UIColor) -> Color {
    Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
}

extension KeyStyle {
    var background: Color {
        switch self {
        case .letter: return dynamic(light: rgb(0xFF, 0xFF, 0xFF), dark: rgb(0x16, 0x16, 0x16))
        case .function: return dynamic(light: rgb(0xED, 0xED, 0xED), dark: rgb(0x0D, 0x0D, 0x0D))
        case .prominent, .mode: return dynamic(light: rgb(0x0A, 0x0A, 0x0A), dark: rgb(0xF5, 0xF5, 0xF5))
        case .switcher: return dynamic(light: rgb(0xFF, 0xFF, 0xFF), dark: rgb(0x0D, 0x0D, 0x0D))
        }
    }
    var foreground: Color {
        switch self {
        case .letter: return Self.letterFg
        case .function: return dynamic(light: rgb(0x0A, 0x0A, 0x0A), dark: rgb(0xF5, 0xF5, 0xF5))
        case .prominent, .mode: return dynamic(light: rgb(0xF7, 0xF7, 0xF7), dark: rgb(0x0D, 0x0D, 0x0D))
        case .switcher: return Self.switcherFg
        }
    }
}

private extension View {
    /// iOS 26+ blurs scroll view edges, which smears the whole short candidate bar; turn it off.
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

/// The bubble's small arrow, pointing down.
private struct TipCaret: View {
    var body: some View {
        Path { p in p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 12, y: 0)); p.addLine(to: CGPoint(x: 6, y: 6)); p.closeSubpath() }
            .fill(KeyStyle.mode.background).frame(width: 12, height: 6)
    }
}

/// The strip a showing tip adds on top of the keyboard: the bubble, its arrow down at the ringed target. Covers no key.
struct TipStrip: View {
    @ObservedObject var model: KeyboardModel
    @State private var bubbleWidth: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            if let tip = model.tip, let target = KeyboardView.tipTarget(tip, keys: model.keys(width: width), width: width) {
                let x = min(max(target.midX - bubbleWidth / 2, 8), width - bubbleWidth - 8)
                VStack(alignment: .leading, spacing: 0) {
                    Text(tip.text(khmer: model.tipKhmer)).font(.system(size: 14)).foregroundColor(KeyStyle.mode.foreground)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.horizontal, 12).frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: KeyStyle.radius, style: .circular).fill(KeyStyle.mode.background))
                        .background(GeometryReader { g in Color.clear.onAppear { bubbleWidth = g.size.width }
                            .onChange(of: g.size.width) { bubbleWidth = $1 } })
                    TipCaret().offset(x: min(max(target.midX - x - 6, 10), max(bubbleWidth - 22, 10)))
                }
                .frame(maxWidth: width - 16, alignment: .leading)
                .offset(x: x, y: 6)
                .transition(.opacity)
            }
        }
    }
}
