import SwiftUI
import UIKit
import os

/// UITextDocumentProxy as TyperCore's TextProxy. The system proxy is read live, so a re-set controller is fine.
final class ProxyAdapter: TextProxy {
    private let proxy: () -> UITextDocumentProxy
    init(_ proxy: @escaping () -> UITextDocumentProxy) { self.proxy = proxy }
    var documentContextBeforeInput: String? { proxy().documentContextBeforeInput }
    func setMarkedText(_ text: String, selectedRange: NSRange) {
        proxy().setMarkedText(text, selectedRange: selectedRange)
    }
    func unmarkText() { proxy().unmarkText() }
    func insertText(_ text: String) { proxy().insertText(text) }
    func deleteBackward() { proxy().deleteBackward() }
}

/// Composer state the SwiftUI view shows; bumped after every event.
final class KeyboardModel: ObservableObject {
    @Published var typed = ""
    @Published var trackpad = false  // holding space: the keys go blank and the finger moves the caret
    @Published var suggestions: [String] = []
    /// English mode: the word before the caret, then up to two iOS completions or fixes for it; empty hides them.
    @Published var englishWords: [String] = []
    /// The Emoji panel is open in place of the keys; `emojiSections` is what it shows, fixed while open.
    @Published var showEmoji = false
    var emojiSections: [EmojiSection] = []
    var emojiTones: (String) -> [String] = { _ in [] }
    var emojiDisplay: (String) -> String = { $0 }
    var emojiSearch: (String) -> [String] = { _ in [] }
    /// Search mode: the Sing letter keys under a field and a results row. Keys edit `emojiQuery`, never the Host app.
    @Published var emojiSearching = false
    @Published var emojiQuery = ""
    /// Recents (as of opening) for an empty query, else the matches.
    var emojiResults: [String] {
        emojiQuery.trimmingCharacters(in: .whitespaces).isEmpty
            ? emojiSections.first { $0.title == "Recently Used" }?.emoji ?? [] : Array(emojiSearch(emojiQuery).prefix(50))
    }
    /// The Clipboard panel is open in place of the keys; `clips` is what it shows, fixed while open.
    @Published var showClipboard = false
    @Published var clips: [Clip] = []
    /// The Clipboard button may show: Full Access and not a password field (the bar still hides it while composing).
    var clipboardAllowed = false
    /// The Fresh clip's text while the strip offers it.
    @Published var fresh: String?
    /// A copy was noticed under a minute ago but not read yet: the strip offers "Paste" without its text.
    @Published var freshPending = false
    @Published var needsGlobe = false
    @Published var shift = Shift.off
    @Published var page = Page.letters
    @Published var mode = "ខ"  // the Composer's mode label
    @Published var layout = Composer.Layout.sing
    @Published var layoutForced = false  // password, email, number: Sing only
    @Published var canToggle = true
    /// The ក button: Sing <-> Khmer letters. False while a phrase is open or the field forces Sing.
    @Published var canSwitch = true
    @Published var form = KeyForm.text
    @Published var metrics = KeyMetrics.phone
    /// Idle hint in the suggestion bar. Nil once the user has typed, or once the hint has been retired.
    @Published var hint: String?
    @Published var returnLabel = "return"
    @Published var returnEnabled = true
    // the app's language, readable only with Full Access; Khmer otherwise
    let tipKhmer = UserDefaults(suiteName: "group.com.hok.khmerswift")?.object(forKey: "khmer") as? Bool ?? true
    @Published var returnProminent = false
    var autoCap = AutoCap.Kind.sentences
    /// The user set shift by hand since the last key; auto-cap leaves it alone until a key is typed.
    var shiftChosen = false
    private var lastShiftTap = Date.distantPast

    /// Keys currently held down, for the highlight and pop-up preview.
    @Published var pressed: [Key] = []
    /// The open long-press panel and its highlighted option.
    @Published var panel: LongPressPanel?
    @Published var panelSelected = 0

    enum Shift { case off, once, lock }
    typealias Page = KeyPage

    /// The one layout both the drawn keys and the touch layer use. Empty while a panel replaces the keys.
    func keys(width: CGFloat) -> [Key] {
        if emojiSearching { return searchKeys(width: width) }
        if showEmoji || showClipboard { return [] }
        return KeyLayout.keys(width: width, page: page, upper: shift != .off && !form.isPad, globe: needsGlobe,
                              khmer: layout == .khmer, form: form, metrics: metrics)
    }

    /// English letters, lowercase, below the field and results row. No emoji key, so space grows over its place.
    private func searchKeys(width: CGFloat) -> [Key] {
        let m = metrics
        let keys = KeyLayout.keys(width: width, page: .letters, upper: false, globe: false, metrics: m)
        guard let page = keys.first(where: { $0.action == .page }) else { return [] }
        let top = m.topClearance + EmojiSearchBar.fieldHeight + 4 + EmojiSearchBar.resultsHeight + 4
        let gap = m.rowGap
        let keyHeight = min(m.keyHeight, (height - 4 - top - 3 * gap) / 4)
        let keysTop = height - 4 - 4 * keyHeight - 3 * gap
        return keys.filter { $0.action != .emoji }.map { k in
            let row = ((k.rect.minY - m.strip) / (m.keyHeight + m.rowGap)).rounded()
            var r = CGRect(x: k.rect.minX, y: keysTop + row * (keyHeight + gap), width: k.rect.width, height: keyHeight)
            if k.action == .space { r = CGRect(x: page.rect.maxX + m.gap, y: r.minY, width: r.maxX - page.rect.maxX - m.gap, height: r.height) }
            return Key(action: k.action, rect: r)
        }
    }

    /// Khmer letters take one row more. The emoji panel and its search use that taller frame too.
    var height: CGFloat {
        let extra = showEmoji || emojiSearching || (layout == .khmer && page == .letters && !form.isPad)
        return metrics.height(extraRow: extra)
    }

    /// Shift once; a quick second tap locks caps; tapping a lock (or a lone shift) turns it off.
    func shiftTapped() {
        let now = Date()
        defer { lastShiftTap = now; shiftChosen = true }
        switch shift {
        case .lock: shift = .off
        case .once: shift = now.timeIntervalSince(lastShiftTap) < 0.4 ? .lock : .off
        case .off: shift = .once
        }
    }
}

/// The keyboard's root view; UIInputViewAudioFeedback is what lets playInputClick() make a sound.
private final class ClickInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
    override init(frame: CGRect, inputViewStyle: UIInputView.Style) {
        super.init(frame: frame, inputViewStyle: inputViewStyle)
        isMultipleTouchEnabled = true  // a second finger may land before the first lifts
    }
    required init?(coder: NSCoder) { fatalError() }
}

final class KeyboardViewController: UIInputViewController {
    private let haptic = UIImpactFeedbackGenerator(style: .light)  // at half intensity: as soft as Apple's keyboard
    private let model = KeyboardModel()
    private var lexicon: [LexiconSwap] = []  // iOS's extra words: contact names and text replacements
    private var wordsAllowed = false  // English word suggestions: plain text fields that allow autocorrection
    /// Application Support, created if needed. Complete protection is set before any file in it is created.
    private static func applicationSupportDirectory() -> URL? {
        guard let url = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        else { return nil }
        try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        return url
    }

    private lazy var clipList: ClipList = {
        // the Keyboard's own sandbox, no App Group: nothing else can read it
        let dir = Self.applicationSupportDirectory()
        return ClipList(store: FileClipStore(url: (dir ?? FileManager.default.temporaryDirectory).appendingPathComponent("clips.json")))
    }()
    /// The Companion app's Clipboard history switch; readable only with Full Access.
    private var clipboardOn: Bool { hasFullAccess && ClipSettings.isOn(UserDefaults(suiteName: ClipSettings.group)) }
    private var heightConstraint: NSLayoutConstraint!
    private var hosting: UIHostingController<KeyboardView>?
    private var screenTraits: UITraitChangeRegistration?
    private var hintRecord = HintRecord.load()
    private var hintCounted = false
    private var periodOn = true
    private var lastKeyboardType: UIKeyboardType?
    private static var sharedEngine: Engine?
    private static let engineQueue = Scheduler.background()  // the shared engine is not thread-safe: one queue for every controller
    private lazy var composer: Composer = {
        let userDir = Self.applicationSupportDirectory()?.path
        if userDir == nil { Logger(subsystem: "com.hok.khmerswift.keyboard", category: "engine").error("no Application Support dir, Learning disabled") }
        // one engine per process: iOS makes a new controller each time the keyboard shows, and a second copy of the
        // data (~20 MB) while an old controller lingers gets the extension killed for memory in long sessions
        let engine = Self.sharedEngine ?? Engine(dataDir: Bundle.main.resourcePath! + "/data", userDir: userDir)
        Self.sharedEngine = engine
        // load failure: an empty Suggester, the keyboard still types Latin
        let suggester: Suggester = engine.loaded ? engine : NoSuggestions()
        let c = Composer(engine: suggester, proxy: ProxyAdapter { [unowned self] in textDocumentProxy }, scheduler: Self.engineQueue,
                         layout: UserDefaults.standard.string(forKey: "layout").flatMap(Composer.Layout.init) ?? .sing)
        c.onSuggestions = { [unowned self] in model.suggestions = composer.suggestions }  // results arrive after the key
        return c
    }()

    /// nil if the bundled data won't load: the emoji key then does nothing.
    private lazy var emojiCatalog: EmojiCatalog? = {
        let url = URL(fileURLWithPath: Bundle.main.resourcePath! + "/data/emoji.json")
        let max = EmojiCatalog.maxEmojiVersion(iOS: ProcessInfo.processInfo.operatingSystemVersion)
        return (try? Data(contentsOf: url)).flatMap { try? EmojiCatalog(data: $0, maxVersion: max, store: UserDefaultsEmojiStore(.standard)) }
    }()

    override func loadView() { view = ClickInputView(frame: .zero, inputViewStyle: .keyboard) }

    /// Key touch-down feedback. Both need Full Access; without it we stay silent.
    /// The app's haptic setting (0 off ... 3 strong; medium is Apple's own softness), read as the keyboard appears.
    private var hapticIntensity: CGFloat = 0.5
    private func readHaptic() {
        let level = UserDefaults(suiteName: "group.com.hok.khmerswift")?.object(forKey: "haptic") as? Int ?? 2
        hapticIntensity = [0, 0.3, 0.5, 0.9][min(max(level, 0), 3)]
    }

    private func keyFeedback() {
        guard hasFullAccess else { return }
        if hapticIntensity > 0 { haptic.impactOccurred(intensity: hapticIntensity) }
        UIDevice.current.playInputClick()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let hosting = UIHostingController(
            rootView: KeyboardView(
                model: model,
                onCandidate: { [unowned self] in handle(composer.candidateTapped($0)) },
                onLatin: { [unowned self] in handle(composer.rawLatin()) },
                onEnglishWord: { [unowned self] in englishWordTapped($0) },
                onEnglish: { [unowned self] in englishTapped() },
                onKhmerScript: { [unowned self] in khmerScriptTapped() },
                onClipboard: { [unowned self] in toggleClipboard() },
                onPaste: { [unowned self] in
                    if let t = model.fresh ?? readPending() { clipPicked(t) } else { updateFresh() }
                },
                onEmoji: { [unowned self] in emojiPicked($0) },
                onClip: { [unowned self] in clipPicked($0) },
                onClearClips: { [unowned self] in keyFeedback(); clipList.clearAll(); model.clips = clipList.list(now: Date()); updateFresh() },
                onPinClip: { [unowned self] c in
                    keyFeedback()
                    if c.isPinned { clipList.unpin(c.text, now: Date()) } else { clipList.pin(c.text, now: Date()) }
                    model.clips = clipList.list(now: Date())
                    updateFresh()
                },
                onHold: { [unowned self] in emojiHeld($0) },
                onSearch: { [unowned self] in keyFeedback(); model.emojiQuery = ""; model.emojiSearching = true },
                onGlobe: { [unowned self] in advanceToNextInputMode() },
                onLetters: { [unowned self] in keyFeedback(); model.showEmoji = false; model.page = .letters; refresh() },  // refresh: back to the layout's height
                onDelete: { [unowned self] in keyFeedback(); textDocumentProxy.deleteBackward() }))  // a grapheme, ZWJ emoji included
        self.hosting = hosting
        hosting.view.translatesAutoresizingMaskIntoConstraints = false
        hosting.view.clipsToBounds = true  // nothing left drawn outside when the height shrinks (Khmer layout -> Latin)
        hosting.view.isMultipleTouchEnabled = true
        addChild(hosting)
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
        NSLayoutConstraint.activate([
            hosting.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            hosting.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            hosting.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        let layer = TouchLayer()
        layer.translatesAutoresizingMaskIntoConstraints = false
        layer.keys = { [unowned self] in model.keys(width: $0) }
        layer.press = { [unowned self] in keyFeedback() }
        layer.fire = { [unowned self] in fire($0) }
        layer.pressedChanged = { [unowned self] in if model.pressed != $0 { model.pressed = $0 } }
        layer.canTrackpad = { [unowned self] in !model.showEmoji && !model.emojiSearching }
        layer.cursorModeStarted = { [unowned self] in
            keyFeedback()
            withAnimation(.easeInOut(duration: 0.15)) { model.trackpad = true }
        }
        layer.cursorModeEnded = { [unowned self] in withAnimation(.easeInOut(duration: 0.15)) { model.trackpad = false } }
        layer.moveCursor = { [unowned self] in moveCaret(clusters: $0, lines: $1) }
        layer.panelChanged = { [unowned self] in model.panel = $0; model.panelSelected = $1 }
        layer.wordDelete = { [unowned self] in deleteWord() }
        layer.globeHold = { [unowned self] view, event in
            guard let event else { return }
            handleInputModeList(from: view, with: event)
        }
        view.addSubview(layer)
        NSLayoutConstraint.activate([
            layer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            layer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            layer.topAnchor.constraint(equalTo: hosting.view.topAnchor),
            layer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        requestSupplementaryLexicon { [weak self] lex in
            self?.lexicon = lex.entries.map { LexiconSwap(userInput: $0.userInput, documentText: $0.documentText) }
        }
        hosting.view.topAnchor.constraint(equalTo: view.topAnchor).isActive = true
        heightConstraint = view.heightAnchor.constraint(equalToConstant: model.height)
        heightConstraint.priority = UILayoutPriority(999)
        heightConstraint.isActive = true
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: KeyboardViewController, _: UITraitCollection) in
            self.pushAppearance()
        }
        screenTraits = UIScreen.main.registerForTraitChanges([UITraitUserInterfaceStyle.self]) { [weak self] (_: UIScreen, _: UITraitCollection) in
            self?.pushAppearance()
        }
    }

    /// Near the screen edges iOS holds a touch's start back while it checks for a system edge swipe: a tap still
    /// lands (start and end arrive together) but a long-press opened late. Keys want touches at once.
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        view.window?.gestureRecognizers?.forEach { $0.delaysTouchesBegan = false }
    }

    /// About how many clusters fit on one visual line of the host's field, which a keyboard can't see: the screen width over
    /// a typical glyph width (Khmer clusters run wider than Latin letters), less a margin for the field's insets.
    /// ponytail: a guess; up/down in wrapped text lands near, not exactly on, the column above.
    private func wrapEstimate(_ before: String?) -> Int {
        let khmer = (before ?? "").suffix(40).unicodeScalars.contains { (0x1780...0x17FF).contains($0.value) }
        return max(10, Int(view.bounds.width * 0.85 / (khmer ? 14 : 8.5)))
    }

    /// iOS can drop a height change made while the keyboard was resizing or off screen: re-assert it on every layout.
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateMetrics()
        if heightConstraint != nil, heightConstraint.constant != model.height { heightConstraint.constant = model.height }
        pushAppearance()
        paintBackground()
    }

    /// Follows the screen, unless the field asked for a light or dark keyboard.
    /// The hosting controller gets a concrete style so SwiftUI redraws without a reload.
    private func pushAppearance() {
        guard view.window != nil, let hosting else { return }
        let screen = view.window?.windowScene?.screen.traitCollection.userInterfaceStyle
            ?? UIScreen.main.traitCollection.userInterfaceStyle
        let keyboard = textDocumentProxy.keyboardAppearance
        let style = KeyboardChrome.resolve(keyboard: keyboard, screen: screen)
        let forced = keyboard == .dark || keyboard == .light
        let parent: UIUserInterfaceStyle = forced ? style : .unspecified
        if overrideUserInterfaceStyle != parent { overrideUserInterfaceStyle = parent }
        if hosting.overrideUserInterfaceStyle != style { hosting.overrideUserInterfaceStyle = style }
    }

    /// iOS 26's rounded container sits a few points above the extension window. An opaque tray
    /// makes that strip a second band. Clear the window so the container is the only surface.
    private func paintBackground() {
        let clear: Bool
        if #available(iOS 26, *) { clear = true } else { clear = false }
        let color: UIColor = clear ? .clear : KeyStyle.trayUI
        view.backgroundColor = color
        view.isOpaque = !clear
        hosting?.view.backgroundColor = color
        hosting?.view.isOpaque = !clear
        guard clear else { return }
        var ancestor = view.superview
        while let current = ancestor {
            current.backgroundColor = .clear
            current.isOpaque = false
            ancestor = current.superview
        }
        view.window?.backgroundColor = .clear
        view.window?.isOpaque = false
        for sub in view.subviews {
            let name = String(describing: type(of: sub))
            if name.contains("VisualEffect") || name.contains("Backdrop") { sub.isHidden = true }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        model.needsGlobe = needsInputModeSwitchKey
        if hasFullAccess { haptic.prepare() }
        readHaptic()
        periodOn = PeriodSettings.isOn(UserDefaults(suiteName: "group.com.hok.khmerswift"))
        applyAppearance()
        traitsChanged()
        noticeCopy()
        refresh()
        if model.hint != nil && !hintCounted {
            hintCounted = true
            hintRecord.shown += 1
            hintRecord.save()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        _ = composer.fieldEnded()
        model.showEmoji = false; model.emojiSearching = false; model.emojiQuery = ""  // reopens on the letters
        model.showClipboard = false
        hintCounted = false
        freshTimer?.cancel()
        refresh()  // also restores the height
    }

    override func textDidChange(_ textInput: UITextInput?) {
        traitsChanged()
        noticeCopy()
        _ = composer.textChanged()
        refresh()
    }

    private func traitsChanged() {
        let t = textDocumentProxy
        let type: FieldType
        switch t.keyboardType {
        case .emailAddress: type = .email
        case .numberPad, .decimalPad, .phonePad, .numbersAndPunctuation, .asciiCapableNumberPad: type = .number
        default: type = .text
        }
        model.autoCap = switch t.autocapitalizationType ?? .sentences {
        case .none: .none
        case .words: .words
        case .allCharacters: .allCharacters
        default: .sentences
        }
        let rt = t.returnKeyType ?? .default
        model.returnProminent = rt != .default
        model.returnLabel = switch rt {
        case .go: "go"
        case .google, .search, .yahoo: "search"
        case .join: "join"
        case .next: "next"
        case .route: "route"
        case .send: "send"
        case .done: "done"
        case .emergencyCall: "emergency"
        case .continue: "continue"
        default: "return"
        }
        _ = composer.fieldTraitsChanged(secure: t.isSecureTextEntry ?? false, type: type)
        if clipboardOn { wiped = false } else if !wiped {  // switched off in the Companion app, or Full Access revoked: delete once
            clipList.wipe(); model.clips = []; model.fresh = nil; model.freshPending = false; pendingAt = nil; wiped = true
        }
        model.clipboardAllowed = clipboardOn && t.isSecureTextEntry != true
        wordsAllowed = type == .text && t.isSecureTextEntry != true && t.autocorrectionType != .no
        applyAppearance()
        let kt = t.keyboardType ?? .default
        if kt != lastKeyboardType {
            lastKeyboardType = kt
            switch kt {
            case .emailAddress: model.form = .email; model.page = .letters
            case .URL: model.form = .url; model.page = .letters
            case .webSearch: model.form = .webSearch; model.page = .letters
            case .numberPad, .asciiCapableNumberPad: model.form = .numberPad
            case .decimalPad: model.form = .decimalPad
            case .phonePad: model.form = .phonePad
            case .numbersAndPunctuation: model.form = .text; model.page = .numbers
            default: model.form = .text; model.page = .letters
            }
        }
    }

    /// Follows the field's keyboardAppearance. `.default` tracks the screen, including a live change.
    private func applyAppearance() { pushAppearance() }

    private func updateMetrics() {
        let screen = view.window?.windowScene?.screen.bounds.size ?? UIScreen.main.bounds.size
        let pad = traitCollection.userInterfaceIdiom == .pad
        let compact = !pad && traitCollection.verticalSizeClass == .compact
        let width = view.bounds.width > 1 ? view.bounds.width : (compact ? max(screen.width, screen.height) : min(screen.width, screen.height))
        let next = KeyMetrics.resolve(width: width, screen: screen, pad: pad, compact: compact)
        if model.metrics != next { model.metrics = next }
    }

    /// A key fired by the touch layer.
    private func fire(_ action: KeyAction) {
        if model.emojiSearching {
            searchKey(action)
            heightConstraint.constant = model.height
            return
        }
        model.showClipboard = false
        func type(_ c: String) { handle(composer.key(c), else: { textDocumentProxy.insertText(c) }) }
        func backToLetters() {
            if model.page != .letters && !model.form.isPad { model.page = .letters }
        }
        switch action {
        case .char(let c):
            if LayerReturn.toLetters(c) { backToLetters() }
            type(c)
        case .space:
            if insertShortcut() {
                backToLetters()
                refresh(afterKey: true)
            } else {
                backToLetters()
                type(" ")
            }
        case .backspace: handle(composer.backspace(), else: { textDocumentProxy.deleteBackward() })
        case .returnKey:
            guard model.returnEnabled else { break }
            backToLetters()
            handle(composer.returnKey(), else: { textDocumentProxy.insertText("\n") })
        case .shift: model.shiftTapped()
        case .symbols: model.page = model.page == .numbers ? .symbols : .numbers
        case .page: model.page = model.page == .letters ? .numbers : .letters
        case .emoji: openEmoji()
        case .globe: advanceToNextInputMode()
        case .dismiss: dismissKeyboard()
        }
        heightConstraint.constant = model.height
    }

    /// The space-bar trackpad. Inside a phrase the caret moves through the marked text. Crossing either
    /// end, or leaving the line, commits the phrase as typed and the leftover travel moves the document.
    private func moveCaret(clusters: Int, lines: Int) {
        let t = textDocumentProxy
        switch composer.trackpad(dx: clusters, lines: lines) {
        case .inside:
            break
        case .committed(let overflow):
            nudge(t, clusters: overflow, lines: lines)
            refresh()
        case .document:
            nudge(t, clusters: clusters, lines: lines)
        }
    }

    /// Lines and clusters from one snapshot. The proxy's context lags a move, so a fast mixed sweep is approximate.
    private func nudge(_ t: UITextDocumentProxy, clusters: Int, lines: Int) {
        let before = t.documentContextBeforeInput
        let after = t.documentContextAfterInput
        let v = lines == 0 ? 0 : lineOffset(before: before, after: after, lines: lines, wrap: wrapEstimate(before))
        let h = clusters == 0 ? 0 : cursorOffset(before: before, after: after, clusters: clusters)
        if v + h != 0 { t.adjustTextPosition(byCharacterOffset: v + h) }
    }

    /// Double-space becomes ". ". A text-replacement shortcut is expanded, then the space is typed as well.
    /// Neither runs while a Khmer phrase is open: that space belongs to the phrase.
    private func insertShortcut() -> Bool {
        guard !composer.isComposing else { return false }
        let before = textDocumentProxy.documentContextBeforeInput
        if periodOn && SpacePeriod.apply(before: before) {
            textDocumentProxy.deleteBackward()
            textDocumentProxy.insertText(". ")
            return true
        }
        if let swap = LexiconReplace.match(before: before, entries: lexicon) {
            for _ in 0..<swap.drop { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(swap.insert)
        }
        return false
    }

    /// Held delete, once it has sped up: the last word of the phrase, or of the text before the caret.
    private func deleteWord() {
        if composer.layout == .khmer || !composer.isComposing {
            let n = max(WordChop.characters(in: textDocumentProxy.documentContextBeforeInput ?? ""), 1)
            for _ in 0..<n { textDocumentProxy.deleteBackward() }
        } else if !composer.deleteWord() {
            textDocumentProxy.deleteBackward()
        }
        refresh(afterKey: true)
    }

    /// While searching, keys edit the query only; return and ABC go back to the grid.
    private func searchKey(_ action: KeyAction) {
        switch action {
        case .char(let c): model.emojiQuery += c
        case .space: model.emojiQuery += " "
        case .backspace: model.emojiQuery = String(model.emojiQuery.dropLast())
        case .returnKey, .page: model.emojiSearching = false
        default: break
        }
    }

    /// Commits the top Suggestion (no learning) and swaps the keys for the Emoji panel.
    private func openEmoji() {
        guard let catalog = emojiCatalog else { return }
        _ = composer.commitTop()
        model.emojiSections = catalog.sections
        model.emojiTones = { [unowned catalog] in catalog.tones(for: $0) }
        model.emojiDisplay = { [unowned catalog] in catalog.display($0) }
        model.emojiSearch = { [unowned catalog] in catalog.search($0) }
        model.showEmoji = true
        refresh(afterKey: true)
    }

    /// Opens the Clipboard panel (committing the top Suggestion first, no learning) or closes it back to where the user was.
    private func toggleClipboard() {
        if model.showClipboard { model.showClipboard = false; return refresh(afterKey: true) }
        guard model.clipboardAllowed else { return }
        _ = composer.commitTop()
        noticeCopy(); _ = readPending(); updateFresh()
        model.clips = clipList.list(now: Date())
        model.showClipboard = true
        refresh(afterKey: true)
    }

    /// A Clip's text goes into the field as typed (never through the Composer) and the panel closes.
    private func clipPicked(_ text: String) {
        keyFeedback()
        textDocumentProxy.insertText(text)
        clipList.markUsed(text, now: Date())
        updateFresh()
        model.showClipboard = false
        refresh(afterKey: true)
    }

    /// The one place that decides when the Keyboard looks at the pasteboard: when it appears and on text input. It never reads
    /// the text (that triggers iOS's "Allow Paste" alert, #144), only notes that a new text copy is waiting; `readPending`
    /// reads it on the user's tap.
    private func noticeCopy() {
        defer { updateFresh() }
        guard clipboardOn else { return }
        let board = UIPasteboard.general
        let count = board.changeCount
        let seen = UserDefaults.standard.object(forKey: "clip.changeCount") as? Int  // the process may be new
        guard count != seen else { return }
        UserDefaults.standard.set(count, forKey: "clip.changeCount")
        guard seen != nil else { return }  // first run: whatever is on the clipboard was copied before Typer was looking
        let hidden: Set = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType"]  // password managers
        guard board.hasStrings, textDocumentProxy.isSecureTextEntry != true, hidden.isDisjoint(with: board.types) else { return }
        pendingAt = Date()
    }

    /// When the unread copy was noticed; kept in the Keyboard's defaults so it survives the process being killed.
    private var pendingAt: Date? {
        get { UserDefaults.standard.object(forKey: "clip.pendingAt") as? Date }
        set { UserDefaults.standard.set(newValue, forKey: "clip.pendingAt") }
    }

    /// Reads the waiting copy (the user's intent: the alert may appear) into the list; returns its text, nil if none or denied.
    private func readPending() -> String? {
        guard clipboardOn, pendingAt != nil else { return nil }
        pendingAt = nil
        guard let text = UIPasteboard.general.string else { return nil }
        clipList.add(text, now: Date())
        return text
    }

    /// Offers the waiting copy as "Paste", or the newest unpasted Clip, for its first minute; then back to punctuation.
    private func updateFresh() {
        let now = Date()
        var age = pendingAt.map { now.timeIntervalSince($0) }
        model.freshPending = model.clipboardAllowed && (age ?? .infinity) < ClipList.freshFor
        let c = model.clipboardAllowed && !model.freshPending ? clipList.fresh(now: now) : nil
        model.fresh = c?.text
        if let c { age = now.timeIntervalSince(c.at) }
        freshTimer?.cancel()
        guard let age, model.freshPending || c != nil else { return }
        let t = DispatchWorkItem { [weak self] in self?.updateFresh(); self?.refresh() }  // refresh redraws the strip without it
        freshTimer = t
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0, ClipList.freshFor - age) + 0.1, execute: t)
    }
    private var freshTimer: DispatchWorkItem?
    private var wiped = false

    /// An emoji's skin tones in the keyboard's long-press panel, as on a Khmer key: the highlighted one goes in on release.
    private func emojiHeld(_ h: EmojiHold) {
        switch h {
        case .began(let options, let current, let cell):
            let p = LongPressPanel(options: options, above: view.convert(cell, from: nil), width: view.bounds.width)
            model.panel = p
            model.panelSelected = options.firstIndex(of: current) ?? 0
            keyFeedback()
        case .moved(let at):
            if let p = model.panel { model.panelSelected = p.index(at: view.convert(at, from: nil).x) }
        case .ended:
            if let p = model.panel, p.options.indices.contains(model.panelSelected) { emojiPicked(p.options[model.panelSelected]) }
            model.panel = nil
        case .cancelled:
            model.panel = nil
        }
    }

    private func emojiPicked(_ e: String) {
        keyFeedback()
        handle(composer.key(e), else: { textDocumentProxy.insertText(e) })
        emojiCatalog?.pick(e)
    }

    /// EN in the bar. From the Khmer layout this returns to Sing and turns English on.
    /// Turning English on retires the hint for good.
    private func englishTapped() {
        keyFeedback()
        if composer.layout == .khmer {
            guard composer.switchLayout() else { return refresh() }
            UserDefaults.standard.set(composer.chosen.rawValue, forKey: "layout")
            model.page = .letters
            model.shift = .off
            if composer.mode != "EN" { _ = composer.toggleMode() }
        } else if composer.toggleMode() {
            if model.shift == .once { model.shift = .off }
            model.shiftChosen = true
        } else {
            return refresh()
        }
        if composer.mode == "EN" {
            hintRecord.used = true
            hintRecord.save()
        }
        refresh()
    }

    /// ក in the bar: Sing letters <-> Khmer letters. Refused while a phrase is open.
    private func khmerScriptTapped() {
        keyFeedback()
        guard composer.switchLayout() else { return refresh() }
        UserDefaults.standard.set(composer.chosen.rawValue, forKey: "layout")
        model.page = .letters
        model.shift = .off
        refresh(afterKey: true)
    }

    /// If the Composer declined the key, do the normal thing.
    private func handle(_ consumed: Bool, else fallback: () -> Void = {}) {
        if !consumed { fallback() }
        refresh(afterKey: true)
    }

    private func refresh(afterKey: Bool = false) {
        let english = composer.layout == .sing && composer.mode == "EN"
        let automatic = textDocumentProxy.enablesReturnKeyAutomatically ?? false
        let before = (english || automatic) ? textDocumentProxy.documentContextBeforeInput : nil
        let after = automatic ? textDocumentProxy.documentContextAfterInput : nil
        model.englishWords = english && wordsAllowed ? Self.englishWords(before: before, lexicon: lexicon.map(\.documentText)) : []
        model.typed = composer.typed
        model.suggestions = composer.suggestions
        if !model.clipboardAllowed || !composer.typed.isEmpty || !model.englishWords.isEmpty { model.showClipboard = false }
        model.mode = composer.mode
        model.layout = composer.layout
        model.layoutForced = composer.layoutForced
        model.canToggle = composer.canToggle
        model.canSwitch = composer.canSwitchLayout
        model.returnEnabled = ReturnGate.enabled(automatic: automatic, before: before, after: after, composing: composer.isComposing)
        if afterKey { model.shiftChosen = false }
        if model.shift != .lock && !model.shiftChosen {  // a typed key or a field change re-decides shift, like Apple's
            model.shift = composer.layout == .sing  // no auto-cap on the Khmer layout
                && AutoCap.shouldShift(before: before, kind: model.autoCap, khmerMode: !english) ? .once : .off
        }
        refreshHint()
        heightConstraint.constant = model.height
    }

    /// The hint is plain text in the bar, only while nothing is typed and it has not been retired.
    private func refreshHint() {
        let offer = composer.layout == .sing && composer.mode != "EN" && composer.canToggle
            && composer.typed.isEmpty && model.fresh == nil && !model.freshPending
            && !model.showClipboard && !model.showEmoji && !model.emojiSearching
            && model.englishWords.isEmpty && hintRecord.visible
        model.hint = offer ? BarHint.text(khmer: model.tipKhmer) : nil
    }
}

extension KeyboardViewController {
    /// The word you were typing becomes the tapped one, then a space; index 0 keeps it as typed.
    fileprivate func englishWordTapped(_ i: Int) {
        let words = model.englishWords
        guard i < words.count else { return }
        if i > 0 {
            for _ in words[0] { textDocumentProxy.deleteBackward() }
            textDocumentProxy.insertText(words[i])
        }
        textDocumentProxy.insertText(" ")
        refresh(afterKey: true)
    }

    private static let checker = UITextChecker()

    /// [typed, best, second] from iOS's English dictionary (and your contacts and text replacements), or [] if no help.
    /// Completions, most likely first; a spelling fix only when nothing completes the word.
    static func englishWords(before: String?, lexicon: [String]) -> [String] {
        guard let before else { return [] }
        let word = String(before.reversed().prefix { $0.isLetter || $0 == "'" }.reversed())
        guard !word.isEmpty, word != "'" else { return [] }
        let range = NSRange(location: 0, length: (word as NSString).length)
        let lower = word.lowercased()
        var found = lexicon.filter { $0.count > word.count && $0.lowercased().hasPrefix(lower) }.prefix(1).map { $0 }
        found += checker.completions(forPartialWordRange: range, in: word, language: "en_US") ?? []
        // a half-typed word looks misspelled ("hel"), so spelling fixes only when nothing completes it ("teh" -> the)
        if found.isEmpty,
           checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: "en_US").location != NSNotFound {
            found += checker.guesses(forWordRange: range, in: word, language: "en_US") ?? []
        }
        var seen: Set<String> = [lower]
        let capital = word.first?.isUppercase == true
        let picks = found.compactMap { w -> String? in
            let w = capital ? w.prefix(1).uppercased() + w.dropFirst() : w
            return seen.insert(w.lowercased()).inserted ? w : nil
        }.prefix(2)
        return picks.isEmpty ? [] : [word] + picks
    }
}

private final class NoSuggestions: Suggester {
    func suggest(_ input: String, _ k: Int) -> [String] { [] }
    func pick(_ input: String, _ index: Int) {}
}
