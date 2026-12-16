import SwiftUI
import UIKit

@main
struct KhmerSwiftApp: App {
    init() {
        // UI tests open the home screen directly. The flag is the onboarded default.
        // A keyboard-flow test may have stored onboarded, so the tour test clears it.
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-show-onboarding") {
            UserDefaults.standard.set(false, forKey: "onboarded")
        } else if args.contains("-onboarded") {
            UserDefaults.standard.set(true, forKey: "onboarded")
        }
    }

    var body: some Scene {
        WindowGroup { RootView() }
    }
}

/// Swiss Press palette for onboarding and the feature and setup sheets.
private extension Color {
    static let page = dynamic(light: (0xF7, 0xF7, 0xF7), dark: (0x0D, 0x0D, 0x0D))
    static let card = dynamic(light: (0xFF, 0xFF, 0xFF), dark: (0x0D, 0x0D, 0x0D))
    static let ink = dynamic(light: (0x0A, 0x0A, 0x0A), dark: (0xF5, 0xF5, 0xF5))
    static let muted = dynamic(light: (0x5C, 0x5C, 0x5C), dark: (0xA3, 0xA3, 0xA3))
    static let accent = dynamic(light: (0x0A, 0x0A, 0x0A), dark: (0xF5, 0xF5, 0xF5))
    static let accentFg = dynamic(light: (0xF7, 0xF7, 0xF7), dark: (0x0D, 0x0D, 0x0D))
    static let sep = dynamic(light: (0xD4, 0xD4, 0xD4), dark: (0x2E, 0x2E, 0x2E))

    static func dynamic(light: (Int, Int, Int), dark: (Int, Int, Int)) -> Color {
        func ui(_ c: (Int, Int, Int)) -> UIColor {
            UIColor(red: CGFloat(c.0) / 255, green: CGFloat(c.1) / 255, blue: CGFloat(c.2) / 255, alpha: 1)
        }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }
}

/// Braun-flat radii. Cards are 4pt. Controls are 3pt outside and 2pt on the inner thumb.
private enum Swiss {
    static let card: CGFloat = 4
    static let control: CGFloat = 3
    static let thumb: CGFloat = 2
    static let icon: CGFloat = 14
    static var hairline: CGFloat { 1 / UIScreen.main.scale }
}

/// Home screen colors. Page, card and icon square are the system grouped backgrounds:
/// #F2F2F7 / #000, #FFFFFF / #1C1C1E and #F2F2F7 / #2C2C2E.
private enum Home {
    static let page = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let iconSquare = Color(uiColor: .tertiarySystemGroupedBackground)
    static let ink = Color(uiColor: .label)
    static let secondary = adaptive(light: 0x6C6C70, dark: 0x8E8E93)
    static let tagline = adaptive(light: 0x000000, dark: 0xEBEBF0)
    static let chevron = adaptive(light: 0x636366, dark: 0x636366)
    static let segmentTrack = adaptive(light: 0xFFFFFF, dark: 0x1C1C1E)
    static let segmentOn = adaptive(light: 0xFFFFFF, dark: 0x3A3A3C)
    static let toggleOff = adaptive(light: 0xE9E9EB, dark: 0x3A3A3C)
    static let sliderTrack = adaptive(light: 0xE5E5EA, dark: 0x3A3A3C)
    static let tickOff = adaptive(light: 0xC7C7CC, dark: 0x8E8E93)
    static let radius: CGFloat = 12
    static var hairline: CGFloat { 1 / UIScreen.main.scale }

    /// System secondary label is about 3.4:1 on white, under WCAG AA. These are the comp's
    /// secondary colors: 4.7:1 on the light page and 5.2:1 on the dark card.
    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        func ui(_ hex: UInt32) -> UIColor {
            UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }
}

private extension View {
    func swissCard(fill: Color = .card, border: Color = .sep, width: CGFloat? = nil) -> some View {
        let line = width ?? Swiss.hairline
        return background(RoundedRectangle(cornerRadius: Swiss.card, style: .circular).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: Swiss.card, style: .circular).strokeBorder(border, lineWidth: line))
    }

    func swissButton() -> some View {
        foregroundColor(Color.accentFg)
            .frame(maxWidth: .infinity).frame(height: 56)
            .background(RoundedRectangle(cornerRadius: Swiss.control, style: .circular).fill(Color.accent))
    }
}

/// The KhmerSwift Slipstream icon. Onboarding uses the tile that matches the page.
private struct BrandIcon: View {
    var side: CGFloat
    var border: Color
    var body: some View {
        Image("HeroIcon")
            .resizable()
            .interpolation(.high)
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: Swiss.icon, style: .circular))
            .overlay(RoundedRectangle(cornerRadius: Swiss.icon, style: .circular).strokeBorder(border, lineWidth: Swiss.hairline))
            .accessibilityHidden(true)
    }
}

/// Home and welcome titles. The name is KhmerSwift in both languages. The motto sits under it.
private struct BrandHeading: View {
    let motto: String
    var mottoSize: CGFloat = 19

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("KhmerSwift")
                .font(.system(size: 40, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(motto).font(.system(size: mottoSize, weight: .medium))
        }
    }
}

/// The Companion app's copy in Khmer and English. iOS has no Khmer system language, so the app has its
/// own switch instead of following the phone's language. iOS menu names stay in English, as on the phone.
private struct Copy {
    let tagline: String
    let setup: String
    let featuresTitle: String
    let steps: [(title: String, detail: String)]
    let clipTitle: String
    let clipDetail: String
    let hapticTitle: String
    let hapticLevels: [String]
    let periodTitle: String
    let periodDetail: String
    let aboutTitle: String
    let about: String
    let openSettings: String
    let tryTitle: String
    let tryHere: String
    let tryHint: String
    let keyboard: String
    let preferences: String
    let privacy: String
    let welcome: String
    let addKeyboard: String
    let tryDetail: String
    /// Onboarding tour pages, in order: type, suggestions, layout, english.
    let tour: [(title: String, detail: String)]
    let next: String
    let start: String
    let done: String

    static let khmer = Copy(
        tagline: "វាយខ្មែរកាន់តែលឿន",
        setup: "ការរៀបចំ",
        featuresTitle: "មុខងារ",
        steps: [
            ("បើក Keyboards", "Settings › General › Keyboard › Keyboards"),
            ("បន្ថែម KhmerSwift", "ចុច Add New Keyboard ហើយជ្រើស KhmerSwift"),
            ("Allow Full Access", "ស្រេចចិត្ត៖ ចុច KhmerSwift ហើយបើកវា ដើម្បីមានការញ័រ សំឡេង និងប្រវត្តិចម្លង"),
            ("ចាប់ផ្តើមវាយ", "ចុចជាប់គ្រាប់ចុចរូបផែនដី ហើយជ្រើស KhmerSwift"),
        ],
        clipTitle: "ប្រវត្តិចម្លង",
        clipDetail: "ចងចាំអ្វីដែលអ្នកចម្លង។ បិទវា នឹងលុបចោលទាំងអស់។",
        hapticTitle: "ញ័រពេលចុច",
        hapticLevels: ["បិទ", "ស្រាល", "មធ្យម", "ខ្លាំង"],
        periodTitle: "ចុចដកឃ្លាពីរដង ដាក់ចំណុច",
        periodDetail: "ចុចដកឃ្លាពីរដងជាប់គ្នា ប្រែជាចំណុច និងដកឃ្លា។",
        aboutTitle: "ទូរស័ព្ទរបស់អ្នក ទិន្នន័យរបស់អ្នក",
        about: "Full Access សម្រាប់តែការញ័រ សំឡេងចុច និងប្រវត្តិចម្លងប៉ុណ្ណោះ។ KhmerSwift មិនប្រើអ៊ីនធឺណិតទេ ហើយអ្វីដែលអ្នកវាយ មិនចេញពីទូរស័ព្ទរបស់អ្នកឡើយ។ ក្តារចុចនៅតែដំណើរការពេញលេញ ទោះបីអ្នកមិនបើកក៏ដោយ។",
        openSettings: "បើក Settings",
        tryTitle: "សាកវាយ",
        tryHere: "nham bay nov",
        tryHint: "វាយខ្មែរឡាតាំង ហើយចុចជម្រើស។",
        keyboard: "ក្តារចុច",
        preferences: "ចំណូលចិត្ត",
        privacy: "ឯកជនភាព",
        welcome: "សូមស្វាគមន៍",
        addKeyboard: "បន្ថែមក្តារចុច",
        tryDetail: "ចុចក្នុងប្រអប់ខាងក្រោម ហើយវាយ knhom tov។ បើមិនឃើញ KhmerSwift សូមចុចជាប់គ្រាប់ចុចរូបផែនដី។",
        tour: [
            ("វាយដូចពេលឆាត", "វាយ knhom tov ជាអក្សរឡាតាំង ហើយចុចពាក្យដែលរំលេច ដើម្បីបានជា ខ្ញុំទៅ។"),
            ("មើលពាក្យដែលស្នើ", "ពាក្យខ្មែរបង្ហាញនៅលើរបារខាងលើគ្រាប់ចុច។ ចុចពាក្យដើម្បីដាក់វា។"),
            ("វាយអក្សរខ្មែរផ្ទាល់", "ចុច ក នៅខាងឆ្វេងរបារ ដើម្បីបើកក្ដារចុចខ្មែរ។ ចុចម្ដងទៀត ដើម្បីត្រឡប់វិញ។"),
            ("ប្ដូរទៅអង់គ្លេស", "ចុច EN នៅខាងឆ្វេងរបារ ដើម្បីវាយអង់គ្លេស។ ចុចម្ដងទៀត ដើម្បីត្រឡប់មកខ្មែរ។"),
        ],
        next: "បន្ទាប់",
        start: "ចាប់ផ្តើម",
        done: "រួចរាល់")

    static let english = Copy(
        tagline: "Type Khmer faster",
        setup: "Setup",
        featuresTitle: "Features",
        steps: [
            ("Open Keyboards", "Settings › General › Keyboard › Keyboards"),
            ("Add KhmerSwift", "Tap Add New Keyboard and pick KhmerSwift"),
            ("Allow Full Access", "Optional: tap KhmerSwift and turn it on for haptics, key sounds and clipboard history"),
            ("Start typing", "Hold the globe key and choose KhmerSwift"),
        ],
        clipTitle: "Clipboard history",
        clipDetail: "Keeps what you copy. Turning it off clears it.",
        hapticTitle: "Haptic feedback",
        hapticLevels: ["Off", "Light", "Medium", "Strong"],
        periodTitle: "Double-space period",
        periodDetail: "Two spaces in a row become a period and a space.",
        aboutTitle: "Your phone, your words",
        about: "Full Access is only for haptics, key clicks and clipboard history. KhmerSwift has no internet access, and nothing you type leaves your phone. The keyboard works fully without it.",
        openSettings: "Open Settings",
        tryTitle: "Try it",
        tryHere: "nham bay nov",
        tryHint: "Type romanized Khmer, then tap the suggestion.",
        keyboard: "Keyboard",
        preferences: "Preferences",
        privacy: "Privacy",
        welcome: "Welcome",
        addKeyboard: "Add the keyboard",
        tryDetail: "Tap the box below and type knhom tov. If you don't see KhmerSwift, hold the globe key.",
        tour: [
            ("Type like you chat", "Type knhom tov in Latin letters, then tap the highlighted word to get ខ្ញុំទៅ."),
            ("See the suggestions", "Khmer words sit in the bar above the keys. Tap one to insert it."),
            ("Type Khmer letters directly", "Tap ក at the left of the bar for the Khmer letter keyboard. Tap it again to come back."),
            ("Switch to English", "Tap EN at the left of the bar to type plain English. Tap it again to go back to Khmer."),
        ],
        next: "Next",
        start: "Start",
        done: "Done")
}

/// Writes key output into a text field in this app. Used when the keyboard is shown on the page
/// instead of as the system input view.
final class FieldProxy: TextProxy {
    weak var field: UITextField?

    var documentContextBeforeInput: String? {
        guard let field else { return nil }
        let end = field.markedTextRange?.start ?? field.selectedTextRange?.start ?? field.endOfDocument
        guard let range = field.textRange(from: field.beginningOfDocument, to: end) else { return "" }
        return field.text(in: range)
    }

    func setMarkedText(_ text: String, selectedRange: NSRange) {
        field?.setMarkedText(text, selectedRange: selectedRange)
    }

    func unmarkText() { field?.unmarkText() }
    func insertText(_ text: String) { field?.insertText(text) }
    func deleteBackward() { field?.deleteBackward() }
}

/// Keeps one keyboard controller for the test launch. The proxy is attached before the view loads.
private final class KeyboardHost {
    let proxy = FieldProxy()
    let keyboard = KeyboardViewController()
    init() { keyboard.hostedProxy = proxy }
}

/// A zero-size input view is ignored, and the system keyboard appears. That keyboard's shift key
/// has the same label as ours, so the test types on it and the Khmer bar never updates.
/// A non-zero stand-in replaces the system keyboard. The page draws our keyboard itself.
private final class EmbeddedTryField: UITextField {
    private let blankInput: UIView = {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        return view
    }()
    private let blankAccessory: UIView = {
        let view = UIView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        return view
    }()
    override var inputView: UIView? {
        get { blankInput }
        set {}
    }
    override var inputAccessoryView: UIView? {
        get { blankAccessory }
        set {}
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        DispatchQueue.main.async { [weak self] in
            self?.reloadInputViews()
            self?.becomeFirstResponder()
        }
    }
}

/// A try field whose keyboard is drawn on the page. The system keyboard stays hidden.
private struct EmbeddedKeyboardField: UIViewRepresentable {
    @Binding var text: String
    let proxy: FieldProxy

    func makeUIView(context: Context) -> EmbeddedTryField {
        let field = EmbeddedTryField()
        field.font = .systemFont(ofSize: 20)
        field.textColor = .label
        field.tintColor = .label
        field.accessibilityIdentifier = "try-field"
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartQuotesType = .no
        field.smartDashesType = .no
        proxy.field = field
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        return field
    }

    func updateUIView(_ field: EmbeddedTryField, context: Context) {
        proxy.field = field
        // Leave the field alone while it is being typed into. A SwiftUI refresh would otherwise
        // put the stale binding back and wipe the word the keyboard just inserted.
        guard !field.isFirstResponder, field.text != text else { return }
        field.text = text
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    final class Coordinator: NSObject {
        @Binding var text: String
        init(text: Binding<String>) { _text = text }
        @objc func changed(_ field: UITextField) { text = field.text ?? "" }
    }
}

/// One key or bar control. It is a real accessibility element, which is what XCUITest can see.
/// A tap here does not reach the touch layer underneath, so the control performs that key itself.
private final class PageAccessControl: UIView {
    var onTap: () -> Void = {}
    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityTraits = .button
        // A fully clear view is see-through to hits since iOS 26, so the tap never arrived.
        backgroundColor = UIColor(white: 0.5, alpha: 0.015)
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        addGestureRecognizer(tap)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func tapped() { onTap() }
}

/// Hosts the keyboard controller's view. The controller stays a child so it still gets appearance callbacks.
private final class KeyboardHostView: UIView {
    let controller: KeyboardViewController
    private var attached = false
    private var access: [String: PageAccessControl] = [:]
    private var syncing = false

    init(_ controller: KeyboardViewController) {
        self.controller = controller
        super.init(frame: .zero)
        isAccessibilityElement = false
        controller.view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(controller.view)
        NSLayoutConstraint.activate([
            controller.view.leadingAnchor.constraint(equalTo: leadingAnchor),
            controller.view.trailingAnchor.constraint(equalTo: trailingAnchor),
            controller.view.topAnchor.constraint(equalTo: topAnchor),
            controller.view.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard !syncing else { return }
        syncing = true
        controller.view.layoutIfNeeded()
        let items = controller.pageAccessItems()
        var live = Set<String>()
        for item in items {
            live.insert(item.identifier)
            let control = access[item.identifier] ?? {
                let created = PageAccessControl()
                addSubview(created)
                access[item.identifier] = created
                return created
            }()
            control.accessibilityIdentifier = item.identifier
            control.accessibilityLabel = item.label
            control.frame = controller.view.convert(item.frame, to: self)
            let identifier = item.identifier
            control.onTap = { [weak self] in self?.controller.pageAccessTapped(identifier) }
            control.isHidden = false
        }
        for (identifier, control) in access where !live.contains(identifier) {
            control.removeFromSuperview()
            access[identifier] = nil
        }
        for item in items {
            if let control = access[item.identifier] { bringSubviewToFront(control) }
        }
        syncing = false
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, !attached, let parent = enclosingController else { return }
        attached = true
        parent.addChild(controller)
        controller.beginAppearanceTransition(true, animated: false)
        controller.endAppearanceTransition()
        controller.didMove(toParent: parent)
    }

    private var enclosingController: UIViewController? {
        var responder: UIResponder? = self
        while let next = responder?.next {
            if let controller = next as? UIViewController { return controller }
            responder = next
        }
        return nil
    }
}

private struct HostedKeyboard: UIViewRepresentable {
    let controller: KeyboardViewController
    func makeUIView(context: Context) -> KeyboardHostView { KeyboardHostView(controller) }
    func updateUIView(_ view: KeyboardHostView, context: Context) {}
}

struct SetupView: View {
    @State private var text = ""
    /// UI tests pass this so the keyboard is drawn under the try field, in this process.
    private var embedKeyboard: Bool { ProcessInfo.processInfo.arguments.contains("-embed-keyboard") }
    @State private var host: KeyboardHost? = ProcessInfo.processInfo.arguments.contains("-embed-keyboard") ? KeyboardHost() : nil
    @FocusState private var typing: Bool
    @AppStorage("khmer", store: UserDefaults(suiteName: "group.com.hok.khmerswift")) private var khmer = true  // shared: the keyboard's tips follow it
    /// Shared with the Keyboard (settings only, same key as TyperCore's ClipSettings); on unless turned off.
    @AppStorage("clipboardHistory", store: UserDefaults(suiteName: "group.com.hok.khmerswift")) private var clipOn = true
    @AppStorage("haptic", store: UserDefaults(suiteName: "group.com.hok.khmerswift")) private var haptic = 2  // 0 off ... 3 strong; the keyboard reads it
    /// Shared with the keyboard. On unless turned off. The keyboard can read it only with Full Access.
    @AppStorage("periodShortcut", store: UserDefaults(suiteName: "group.com.hok.khmerswift")) private var periodOn = true
    @State private var sheet: HomeSheet?
    /// Khmer stacks vowels and subscripts above and below the line, so wrapped Khmer needs more air.
    private var lineGap: CGFloat { khmer ? 7 : 2 }

    var body: some View {
        let copy = khmer ? Copy.khmer : Copy.english
        // The page color runs under the status bar. The scroll view stays in the safe area.
        ZStack {
            Home.page.ignoresSafeArea()
            ScrollViewReader { scroller in
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        header(copy)
                        keyboard(copy)
                        preferences(copy)
                        privacy(copy)
                        tryIt(copy).id("try")  // the gap stays above the keyboard
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 16)  // the helper clears the home indicator
                }
                .scrollDismissesKeyboard(.never)
                .contentShape(Rectangle())
                .onTapGesture { typing = false }  // tap outside the field closes the keyboard
                .onChange(of: typing) { _, on in
                    guard on else { return }
                    // wait for the keyboard to take its space, then lift the field above it
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        withAnimation { scroller.scrollTo("try", anchor: .bottom) }
                    }
                }
            }
        }
    }

    private func header(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                HomeIcon()
                Spacer(minLength: 12)
                HomeLanguageSwitch()
            }
            .frame(minHeight: 72)
            Text("KhmerSwift")
                .font(.system(size: 48, weight: .heavy))
                .tracking(-1.6)
                .foregroundColor(Home.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 16)
            Text(copy.tagline)
                .font(.system(size: 22, weight: .medium))
                .tracking(-0.3)
                .foregroundColor(Home.tagline)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
        }
    }

    /// Features and Setup, each on its own sheet: the home screen stays short.
    private func keyboard(_ copy: Copy) -> some View {
        section(copy.keyboard) {
            VStack(spacing: 0) {
                linkRow(copy.featuresTitle, icon: "sparkles") { sheet = .features }
                hairline(inset: 64)  // 16pt row padding + 36pt icon + 12pt gap
                linkRow(copy.setup, icon: "keyboard") { sheet = .setup }
            }
            .homeCard()
        }
        .sheet(item: $sheet) { which in
            Group {
                switch which {
                case .features: FeatureCarousel(copy: copy, lineGap: lineGap, tipsKhmer: khmer) { sheet = nil }
                case .setup: ScrollView { SetupSteps(copy: copy, lineGap: lineGap).padding(.vertical, 24) }
                }
            }
            .padding(.top, 36)  // under the close button
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.page)
            .overlay(alignment: .topTrailing) {
                Button { sheet = nil } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundColor(.ink)
                        .frame(width: 32, height: 32)
                        .background(RoundedRectangle(cornerRadius: Swiss.control, style: .circular).fill(Color.card))
                        .overlay(RoundedRectangle(cornerRadius: Swiss.control, style: .circular).strokeBorder(Color.sep, lineWidth: Swiss.hairline))
                }
                .accessibilityLabel(khmer ? "បិទ" : "Close")
                .padding(16)
            }
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(0)
            .presentationDetents(which == .features ? [.height(610)] : [.large])  // the carousel needs about this much
        }
    }

    private func linkRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .regular))
                    .foregroundColor(Home.ink)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Home.iconSquare))
                    .accessibilityHidden(true)
                Text(title).font(.system(size: 17)).foregroundColor(Home.ink)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Home.chevron)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Clipboard history, the double-space period, and haptics, one card.
    private func preferences(_ copy: Copy) -> some View {
        section(copy.preferences) {
            VStack(spacing: 0) {
                Toggle(isOn: $clipOn) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(copy.clipTitle).font(.system(size: 17)).foregroundColor(Home.ink)
                        Text(copy.clipDetail).font(.system(size: 13)).foregroundColor(Home.secondary)
                    }
                }
                .toggleStyle(InkToggleStyle())
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                hairline(inset: 16)
                Toggle(isOn: $periodOn) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(copy.periodTitle).font(.system(size: 17)).foregroundColor(Home.ink)
                        Text(copy.periodDetail).font(.system(size: 13)).foregroundColor(Home.secondary)
                    }
                }
                .toggleStyle(InkToggleStyle())
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                hairline(inset: 16)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(copy.hapticTitle).font(.system(size: 17)).foregroundColor(Home.ink)
                        Spacer()
                        Text(copy.hapticLevels[haptic]).font(.system(size: 17)).foregroundColor(Home.secondary)
                    }
                    HStack(spacing: 12) {
                        Image(systemName: "iphone.slash")
                            .font(.system(size: 20))
                            .foregroundColor(Home.secondary)
                            .frame(width: 24, height: 24)
                        StepSlider(value: $haptic, steps: copy.hapticLevels.count)
                        Image(systemName: "iphone.radiowaves.left.and.right")
                            .font(.system(size: 20))
                            .foregroundColor(Home.secondary)
                            .frame(width: 24, height: 24)
                    }
                    .accessibilityElement()
                    .accessibilityLabel(copy.hapticTitle)
                    .accessibilityAdjustableAction { dir in
                        haptic = dir == .increment ? min(haptic + 1, 3) : max(haptic - 1, 0)
                    }
                    .accessibilityValue(copy.hapticLevels[haptic])
                    .onChange(of: haptic) { _, level in  // feel the level picked, as the keyboard will play it
                        guard level > 0 else { return }
                        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: [0, 0.3, 0.5, 0.9][level])
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 8)
            }
            .homeCard()
        }
    }

    private func privacy(_ copy: Copy) -> some View {
        section(copy.privacy) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 20))
                    .foregroundColor(Home.ink)
                    .frame(width: 24, height: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(copy.aboutTitle).font(.system(size: 17, weight: .semibold)).foregroundColor(Home.ink)
                    Text(copy.about).font(.system(size: 15)).foregroundColor(Home.secondary).lineSpacing(lineGap)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .homeCard()
        }
    }

    private func tryIt(_ copy: Copy) -> some View {
        section(copy.tryTitle) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(copy.tryHere)
                            .font(.system(size: 20))
                            .foregroundColor(Home.secondary)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    if embedKeyboard, let host {
                        EmbeddedKeyboardField(text: $text, proxy: host.proxy)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .accessibilityLabel(copy.tryHere)
                    } else {
                        TextField("", text: $text, axis: .vertical)
                            .font(.system(size: 20))
                            .foregroundColor(Home.ink)
                            .lineLimit(2...5)
                            .accessibilityIdentifier("try-field")
                            .focused($typing)
                            .tint(Home.ink)
                            .accessibilityLabel(copy.tryHere)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .topLeading)
                .homeCard()
                if embedKeyboard, let host {
                    HostedKeyboard(controller: host.keyboard)
                        .frame(maxWidth: .infinity)
                        .frame(height: 300)
                }
                Text(copy.tryHint)
                    .font(.system(size: 13))
                    .foregroundColor(Home.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
            }
        }
    }

    /// One group per card, as an inset list section is. The header names the container. Each row stays focusable.
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle(title)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13))
            .foregroundColor(Home.secondary)
            .textCase(nil)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func hairline(inset: CGFloat) -> some View {
        Rectangle()
            .fill(Color(uiColor: .separator))
            .frame(height: Home.hairline)
            .padding(.leading, inset)
    }
}

private extension View {
    func homeCard() -> some View {
        background(RoundedRectangle(cornerRadius: Home.radius, style: .continuous).fill(Home.card))
    }
}

/// Light Slipstream tile on the dark page, dark tile on the light page. These imagesets have
/// no appearance variant, so the header does not follow HeroIcon's page-matched pair.
private struct HomeIcon: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Image(scheme == .dark ? "SlipstreamLight" : "SlipstreamDark")
            .resizable()
            .interpolation(.high)
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// ខ្មែរ / EN. A 44pt capsule segmented control. The same AppStorage key as the keyboard's tips.
private struct HomeLanguageSwitch: View {
    @AppStorage("khmer", store: UserDefaults(suiteName: "group.com.hok.khmerswift")) private var khmer = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 0) {
            segment("ខ្មែរ", on: khmer, khmerLabel: true) { khmer = true }
            segment("EN", on: !khmer, khmerLabel: false) { khmer = false }
        }
        .padding(3)
        .frame(height: 44)
        .fixedSize(horizontal: true, vertical: false)
        .background(Capsule().fill(Home.segmentTrack))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(khmer ? "ភាសា ខ្មែរ" : "Language, English")
    }

    private func segment(_ label: String, on: Bool, khmerLabel: Bool, select: @escaping () -> Void) -> some View {
        let dark = scheme == .dark
        return Text(label)
            .font(.system(size: 16, weight: khmerLabel ? .medium : .semibold))
            .foregroundColor(on || !dark ? Home.ink : Home.secondary)
            .lineLimit(1)
            .padding(.bottom, khmerLabel ? 2 : 0)
            .padding(.horizontal, 14)
            .frame(minWidth: 60, maxHeight: .infinity)
            .background {
                if on {
                    Capsule()
                        .fill(Home.segmentOn)
                        .shadow(color: dark ? .clear : .black.opacity(0.12), radius: 4, y: 3)
                        .shadow(color: dark ? .clear : .black.opacity(0.04), radius: 0.5, y: 1)
                }
            }
            .contentShape(Capsule())
            .onTapGesture { withAnimation(.snappy) { select() } }
    }
}

/// On state is a white track with a black knob in dark mode, and a black track with a white knob in light mode.
private struct InkToggleStyle: ToggleStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let dark = scheme == .dark
        let on = configuration.isOn
        HStack(spacing: 16) {
            configuration.label
            Spacer(minLength: 16)
            Capsule()
                .fill(on ? (dark ? Color.white : Color.black) : Home.toggleOff)
                .frame(width: 51, height: 31)
                .overlay(alignment: on ? .trailing : .leading) {
                    Circle()
                        .fill(on && dark ? Color.black : Color.white)
                        .frame(width: 27, height: 27)
                        .padding(2)
                }
                .animation(.easeInOut(duration: 0.2), value: on)
        }
        .contentShape(Rectangle())
        .onTapGesture { configuration.isOn.toggle() }
    }
}

/// Onboarding's language switch. The home screen has its own 44pt control.
private struct LanguageSwitch: View {
    @AppStorage("khmer", store: UserDefaults(suiteName: "group.com.hok.khmerswift")) private var khmer = true  // shared: the keyboard's tips follow it

    var body: some View {
        HStack(spacing: 0) {
            ForEach([(true, "ខ្មែរ"), (false, "EN")], id: \.0) { isKhmer, label in
                let selected = khmer == isKhmer
                Text(label).font(.system(size: 15, weight: .semibold))
                    .foregroundColor(selected ? Color.accentFg : Color.ink)
                    .padding(.horizontal, 14).frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: Swiss.thumb, style: .circular)
                        .fill(selected ? Color.accent : Color.clear))
                    .contentShape(RoundedRectangle(cornerRadius: Swiss.thumb, style: .circular))
                    .onTapGesture { withAnimation(.snappy) { khmer = isKhmer } }
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: Swiss.control, style: .circular)
            .strokeBorder(Color.ink, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(khmer ? "ភាសា ខ្មែរ" : "Language, English")
    }
}

private struct SettingsButton: View {
    let label: String

    var body: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        } label: {
            HStack {
                Text(label).font(.system(size: 18, weight: .bold))
                Image(systemName: "arrow.up.right").font(.system(size: 16, weight: .bold))
            }
            .swissButton()
        }
        .buttonStyle(.plain)
    }
}

/// First launch shows the onboarding; after that the setup screen is home.
private struct RootView: View {
    @AppStorage("onboarded") private var onboarded = false

    var body: some View {
        if onboarded { SetupView() } else { OnboardingView(done: { onboarded = true }) }
    }
}

/// Seven pages: welcome, four feature pages, setup, then try. iOS can't tell if the keyboard is enabled, so nothing is detected.
private struct OnboardingView: View {
    let done: () -> Void
    @State private var page = 0
    @State private var text = ""
    @FocusState private var typing: Bool
    @AppStorage("khmer", store: UserDefaults(suiteName: "group.com.hok.khmerswift")) private var khmer = true  // shared: the keyboard's tips follow it
    private var lineGap: CGFloat { khmer ? 7 : 2 }
    private var last: Int { TourScene.allCases.count + 2 }  // welcome, the tour, setup, then try

    var body: some View {
        let copy = khmer ? Copy.khmer : Copy.english
        VStack(spacing: 0) {
            HStack { Spacer(); LanguageSwitch() }.padding(.horizontal, 20).padding(.top, 12)
            TabView(selection: $page) {
                welcome(copy).tag(0)
                ForEach(Array(TourScene.allCases.enumerated()), id: \.offset) { i, scene in
                    FeaturePage(scene: scene, title: copy.tour[i].title, detail: copy.tour[i].detail,
                                lineGap: lineGap, tipsKhmer: khmer)
                        .tag(i + 1)
                }
                addKeyboard(copy).tag(TourScene.allCases.count + 1)  // after the features: seen what it does, then set it up, then try it
                tryPage(copy).tag(last)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .onAppear {  // dots must show on both the light and the dark page
                UIPageControl.appearance().currentPageIndicatorTintColor = UIColor(Color.accent)
                UIPageControl.appearance().pageIndicatorTintColor = UIColor(Color.muted).withAlphaComponent(0.4)
            }
            Button {
                if page < last { withAnimation { page += 1 } } else { done() }
            } label: {
                Text(page < last ? copy.next : copy.start).font(.system(size: 18, weight: .bold))
                    .swissButton()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("onboarding-next")
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
        .background(Color.page.ignoresSafeArea())
        .tint(.ink)
    }

    private func welcome(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            BrandIcon(side: 88, border: .sep)
            Text(copy.welcome).font(.system(size: 17, weight: .semibold)).foregroundColor(.muted)
                .accessibilityIdentifier("onboarding-welcome")
            BrandHeading(motto: copy.tagline, mottoSize: 22)
                .foregroundColor(.ink)
                .lineSpacing(lineGap)
            HStack(spacing: 8) {
                Text("knhom tov").font(.system(size: 17, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 10).frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: Swiss.control, style: .circular).fill(Color.sep))
                Image(systemName: "arrow.right").font(.system(size: 13, weight: .bold)).foregroundColor(.muted)
                Text("ខ្ញុំទៅ").font(.system(size: 20, weight: .bold)).foregroundColor(.accentFg)
                    .padding(.horizontal, 10).frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: Swiss.control, style: .circular).fill(Color.accent))
            }
            Spacer(); Spacer()
        }
        .padding(.horizontal, 28).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func addKeyboard(_ copy: Copy) -> some View {
        ScrollView { SetupSteps(copy: copy, lineGap: lineGap, titleID: "onboarding-setup").padding(.vertical, 16).padding(.bottom, 30) }
    }

    private func tryPage(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.tryTitle).font(.system(size: 28, weight: .bold))
                .accessibilityIdentifier("onboarding-try")
            Text(copy.tryDetail).font(.system(size: 15)).foregroundColor(.muted).lineSpacing(lineGap)
            TextField(copy.tryHere, text: $text, axis: .vertical)
                .font(.system(size: 20)).lineLimit(2...5)
                .accessibilityIdentifier("try-field")
                .focused($typing)
                .tint(.ink)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: Swiss.card, style: .circular).fill(Color.card))
                .overlay(RoundedRectangle(cornerRadius: Swiss.card, style: .circular)
                    .strokeBorder(typing ? Color.ink : Color.sep, lineWidth: typing ? 2 : Swiss.hairline))
            Spacer()
        }
        .padding(.horizontal, 20).padding(.top, 16)
        .background(Color.page.opacity(0.001))  // hit-testable, so a tap outside the field closes the keyboard
        .onTapGesture { typing = false }
    }
}

/// Tour pages, in the same order as `Copy.tour`: type, suggestions, Khmer letters, English.
private enum TourScene: CaseIterable {
    case type, suggestions, layout, english

    /// The control the pulsing ring sits on. These are the marks KeyboardView reports.
    var mark: String {
        switch self {
        case .type: return KeyboardMarkKey.top
        case .suggestions: return KeyboardMarkKey.list
        case .layout: return KeyboardMarkKey.khmer
        case .english: return KeyboardMarkKey.english
        }
    }

    var pageID: String {
        switch self {
        case .type: return "onboarding-type"
        case .suggestions: return "onboarding-suggestions"
        case .layout: return "onboarding-layout"
        case .english: return "onboarding-english"
        }
    }

    fileprivate func apply(to model: KeyboardModel, tipsKhmer: Bool) {
        model.needsGlobe = false
        model.page = .letters
        model.form = .text
        model.returnLabel = "return"
        model.returnEnabled = true
        model.showClipboard = false
        model.englishWords = []
        switch self {
        case .type, .suggestions:
            model.layout = .sing
            model.mode = "ខ"
            model.typed = TourWords.phrase
            model.suggestions = TourWords.words
            model.showAll = self == .suggestions
            model.shift = .off
            model.canToggle = false
            model.canSwitch = false
            model.hint = nil
            model.clipboardAllowed = false
        case .layout:
            model.layout = .khmer
            model.mode = "ខ"
            model.typed = ""
            model.suggestions = []
            model.showAll = false
            model.shift = .off  // the Khmer layout does not auto-cap
            model.canToggle = true
            model.canSwitch = true
            model.hint = BarHint.text(khmer: tipsKhmer)
            model.clipboardAllowed = true
        case .english:
            model.layout = .sing
            model.mode = "ខ"
            model.typed = ""
            model.suggestions = []
            model.showAll = false
            model.shift = .once  // an empty sentence field is shifted, like the system keyboard
            model.canToggle = true
            model.canSwitch = true
            model.hint = BarHint.text(khmer: tipsKhmer)
            model.clipboardAllowed = true
        }
    }
}

/// Candidates for the tour's "knhom tov" pages. The engine's list when the data is in the bundle.
private enum TourWords {
    static let phrase = "knhom tov"
    static let fallback = ["ខ្ញុំទៅ", "ខ្ញុំទៅង", "ខ្ញុំទៅរ", "ខ្ញុំទៅស", "ខ្ញុំទៅល", "ខ្ញុំទៅវ", "ខ្ញុំទៅព", "ខ្ញុំទៅម", "ខ្ញុំទៅយ"]

    static let words: [String] = {
        let dir = (Bundle.main.resourcePath ?? "") + "/data"
        guard FileManager.default.fileExists(atPath: dir + "/lexicon.tsv") else { return fallback }
        let engine = Engine(dataDir: dir, userDir: nil)
        guard engine.loaded else { return fallback }
        let found = engine.suggest(phrase, 9)
        // A long top candidate drops the second cell. The tour shows both, so use the sample.
        return keepsSecond(found) ? found : fallback
    }()

    /// True when a 320 pt bar, narrower than the tour card, still has a second-candidate cell.
    private static func keepsSecond(_ words: [String]) -> Bool {
        guard words.count > 1 else { return false }
        let size = SuggestionBar.candidatePointSize
        func width(_ text: String) -> CGFloat {
            ceil((text as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: size)]).width)
        }
        let chip = width("\(words.count)") + 4 + 12 + SuggestionBar.cellPadding * 2
        let frames = SuggestionBar.typingFrames(
            barWidth: 320, chip: chip, quoted: width("\u{201C}\(phrase)\u{201D}"),
            top: width(words[0]), second: width(words[1]), divider: 1, hasSecond: true)
        return frames.contains { $0.slot == .secondCandidate }
    }
}

/// KeyboardView, in the state this tour page describes. The ring reads the view's own marks.
private struct TourKeyboard: View {
    let scene: TourScene
    @StateObject private var model: KeyboardModel
    @Environment(\.verticalSizeClass) private var vSize

    init(scene: TourScene, tipsKhmer: Bool) {
        self.scene = scene
        let model = KeyboardModel()
        let screen = UIScreen.main.bounds.size
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        model.metrics = KeyMetrics.resolve(width: min(screen.width, screen.height), screen: screen, pad: pad, compact: false)
        scene.apply(to: model, tipsKhmer: tipsKhmer)
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        KeyboardView(
            model: model,
            onCandidate: { _ in },
            onLatin: {},
            onEnglishWord: { _ in },
            onEnglish: {},
            onKhmerScript: {},
            onClipboard: {},
            onPaste: {},
            onClip: { _ in },
            onClearClips: {},
            onPinClip: { _ in })
            .frame(height: model.height)
            .frame(maxWidth: .infinity)
            .clipped()
            .background {
                GeometryReader { geo in
                    Color(uiColor: KeyStyle.trayUI)
                        .onAppear { fit(geo.size.width) }
                        .onChange(of: geo.size.width) { _, width in fit(width) }
                }
            }
            .allowsHitTesting(false)  // the page swipe and Next stay in charge
    }

    /// Same metrics the keyboard controller picks for this screen, at the card's width.
    private func fit(_ width: CGFloat) {
        guard width > 1 else { return }
        let screen = UIScreen.main.bounds.size
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        let compact = !pad && vSize == .compact
        let next = KeyMetrics.resolve(width: width, screen: screen, pad: pad, compact: compact)
        if model.metrics != next { model.metrics = next }
    }
}

/// One feature: title, a line or two, and the live keyboard with a pulsing ring on what to look at.
private struct FeaturePage: View {
    let scene: TourScene
    let title: String
    let detail: String
    let lineGap: CGFloat
    let tipsKhmer: Bool
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.system(size: 28, weight: .bold))
                .accessibilityIdentifier(scene.pageID)
            Text(detail).font(.system(size: 17)).foregroundColor(.muted).lineSpacing(lineGap)
            TourKeyboard(scene: scene, tipsKhmer: tipsKhmer)
                .id(tipsKhmer)
                .background(Color(uiColor: KeyStyle.trayUI))
                .clipShape(RoundedRectangle(cornerRadius: Swiss.card, style: .circular))
                .overlay(RoundedRectangle(cornerRadius: Swiss.card, style: .circular).strokeBorder(Color.sep, lineWidth: Swiss.hairline))
                .overlayPreferenceValue(KeyboardMark.self) { marks in  // after the clip, so the pulsing ring is never cut
                    GeometryReader { g in
                        if let anchor = marks[scene.mark] { ringView(g[anchor]) }
                    }
                }
                .padding(.top, 10)
            Spacer()
        }
        .padding(.horizontal, 20).padding(.top, 16).frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
    }

    private func ringView(_ rect: CGRect) -> some View {
        let r = rect.insetBy(dx: -4, dy: -4)
        return RoundedRectangle(cornerRadius: 3.5, style: .circular)
            .stroke(Color.accent, lineWidth: 2)
            .frame(width: r.width, height: r.height)
            .scaleEffect(pulse ? 1.05 : 1).opacity(pulse ? 0.65 : 1)
            .position(x: r.midX, y: r.midY)
            .accessibilityHidden(true)
    }
}

private enum HomeSheet: Identifiable {
    case features, setup
    var id: Self { self }
}

/// The onboarding's feature pages as a swipeable carousel, with Next (Done on the last): the home screen's Features.
private struct FeatureCarousel: View {
    let copy: Copy
    let lineGap: CGFloat
    let tipsKhmer: Bool
    let close: () -> Void
    @State private var page = 0

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(Array(TourScene.allCases.enumerated()), id: \.offset) { i, scene in
                    FeaturePage(scene: scene, title: copy.tour[i].title, detail: copy.tour[i].detail,
                                lineGap: lineGap, tipsKhmer: tipsKhmer)
                        .padding(.bottom, 36)  // room for the page dots
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            Button {
                if page < TourScene.allCases.count - 1 { withAnimation { page += 1 } } else { close() }
            } label: {
                Text(page < TourScene.allCases.count - 1 ? copy.next : copy.done).font(.system(size: 18, weight: .bold))
                    .swissButton()
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20).padding(.bottom, 12)
        }
        .onAppear {  // dots must show on both the light and the dark page
            UIPageControl.appearance().currentPageIndicatorTintColor = UIColor(Color.accent)
            UIPageControl.appearance().pageIndicatorTintColor = UIColor(Color.muted).withAlphaComponent(0.4)
        }
    }
}

/// How to add the keyboard, and the button to Settings: onboarding's setup page and the home screen's Setup.
private struct SetupSteps: View {
    let copy: Copy
    let lineGap: CGFloat
    var titleID: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.addKeyboard).font(.system(size: 28, weight: .bold)).padding(.bottom, 4)
                .accessibilityIdentifier(titleID ?? "setup-title")
            ForEach(Array(copy.steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .top, spacing: 14) {
                    Text("\(i + 1)").font(.system(size: 17, weight: .bold)).foregroundColor(.accentFg)
                        .frame(width: 34, height: 34).background(RoundedRectangle(cornerRadius: Swiss.control, style: .circular).fill(Color.accent))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(step.title).font(.system(size: 17, weight: .semibold))
                        Text(step.detail).font(.system(size: 15)).foregroundColor(.muted).lineSpacing(lineGap)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .swissCard()
            }
            SettingsButton(label: copy.openSettings).padding(.top, 6)
        }
        .padding(.horizontal, 20)
    }
}

/// A slider that rests only on its ticks: the knob follows the finger, then settles on the nearest tick.
private struct StepSlider: View {
    @Binding var value: Int
    let steps: Int
    @State private var drag: CGFloat?  // the knob's x while dragging

    var body: some View {
        GeometryReader { g in
            let knob: CGFloat = 28
            let tick: CGFloat = 6
            let span = g.size.width - knob
            let x = drag ?? CGFloat(value) / CGFloat(steps - 1) * span
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2, style: .circular).fill(Home.sliderTrack).frame(height: 4).padding(.horizontal, knob / 2)
                if x > 0 {
                    RoundedRectangle(cornerRadius: 2, style: .circular).fill(Home.ink).frame(width: x, height: 4).padding(.leading, knob / 2)
                }
                ForEach(0..<steps, id: \.self) { i in
                    Circle().fill(CGFloat(i) / CGFloat(steps - 1) * span <= x + 0.5 ? Home.ink : Home.tickOff)
                        .frame(width: tick, height: tick)
                        .offset(x: CGFloat(i) / CGFloat(steps - 1) * span + knob / 2 - tick / 2)
                }
                Circle().fill(Home.ink)
                    .frame(width: knob, height: knob)
                    .shadow(color: .black.opacity(0.5), radius: 1.5, y: 1)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.2), lineWidth: 0.5))
                    .offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { d in
                    let nx = min(max(d.location.x - knob / 2, 0), span)
                    drag = nx
                    let step = Int((nx / span * CGFloat(steps - 1)).rounded())
                    if step != value { value = step }  // pick (and feel) each tick as it is passed
                }
                .onEnded { _ in withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { drag = nil } })
        }
        .frame(height: 44)
    }
}
