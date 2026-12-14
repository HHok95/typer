import SwiftUI

@main
struct KhmerSwiftApp: App {
    init() {
        // UI tests open the home screen directly. The flag is the onboarded default.
        if ProcessInfo.processInfo.arguments.contains("-onboarded") {
            UserDefaults.standard.set(true, forKey: "onboarded")
        }
    }

    var body: some Scene {
        WindowGroup { RootView() }
    }
}

/// Swiss Press palette. Light and dark are inverted on the hero and flat everywhere else.
private extension Color {
    static let hero = dynamic(light: (0x0A, 0x0A, 0x0A), dark: (0xF5, 0xF5, 0xF5))
    static let heroFg = dynamic(light: (0xF7, 0xF7, 0xF7), dark: (0x0D, 0x0D, 0x0D))
    static let page = dynamic(light: (0xF7, 0xF7, 0xF7), dark: (0x0D, 0x0D, 0x0D))
    static let card = dynamic(light: (0xFF, 0xFF, 0xFF), dark: (0x0D, 0x0D, 0x0D))
    static let darkCard = dynamic(light: (0xFF, 0xFF, 0xFF), dark: (0x0D, 0x0D, 0x0D))
    static let darkCardFg = dynamic(light: (0x0A, 0x0A, 0x0A), dark: (0xF5, 0xF5, 0xF5))
    static let ink = dynamic(light: (0x0A, 0x0A, 0x0A), dark: (0xF5, 0xF5, 0xF5))
    static let muted = dynamic(light: (0x5C, 0x5C, 0x5C), dark: (0xA3, 0xA3, 0xA3))
    static let accent = dynamic(light: (0x0A, 0x0A, 0x0A), dark: (0xF5, 0xF5, 0xF5))
    static let accentFg = dynamic(light: (0xF7, 0xF7, 0xF7), dark: (0x0D, 0x0D, 0x0D))
    static let sep = dynamic(light: (0xD4, 0xD4, 0xD4), dark: (0x2E, 0x2E, 0x2E))
    static let track = dynamic(light: (0xD4, 0xD4, 0xD4), dark: (0x2E, 0x2E, 0x2E))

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

/// The KhmerSwift Slipstream icon, clipped to the hero tile.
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
        tryHere: "knhom tov sala rean",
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
        tagline: "Type Khmer Faster",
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
        tryHere: "knhom tov sala rean",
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

struct SetupView: View {
    @State private var text = ""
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
        ScrollViewReader { scroller in
        ScrollView {
            VStack(spacing: 0) {
                hero(copy)
                VStack(alignment: .leading, spacing: 28) {
                    links(copy)
                    settings(copy)
                    privacy(copy)
                    tryIt(copy).padding(.bottom, 24).id("try")  // the gap stays above the keyboard
                }
                .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 40)
                .background(Color.page)
                .offset(y: -24)  // the sheet slides up over the hero
            }
        }
        .background(alignment: .top) {
            VStack(spacing: 0) { Color.hero; Color.page }.ignoresSafeArea()  // hero under the top bounce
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
        .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 0).background(.ultraThinMaterial) }
        .tint(.ink)
        }
    }

    private func hero(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                BrandIcon(side: 64, border: .heroFg)
                Spacer()
                LanguageSwitch(onHero: true)
            }
            BrandHeading(motto: copy.tagline)
        }
        .foregroundColor(.heroFg)
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 48)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.hero)
    }

    /// Features and Setup, each on its own sheet: the home screen stays short.
    private func links(_ copy: Copy) -> some View {
        VStack(spacing: 0) {
            linkRow(copy.featuresTitle, icon: "sparkles") { sheet = .features }
            Divider().padding(.leading, 58)
            linkRow(copy.setup, icon: "keyboard") { sheet = .setup }
        }
        .swissCard()
        .sheet(item: $sheet) { which in
            Group {
                switch which {
                case .features: FeatureCarousel(copy: copy, lineGap: lineGap) { sheet = nil }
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
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundColor(.accentFg)
                    .frame(width: 30, height: 30).background(RoundedRectangle(cornerRadius: Swiss.control, style: .circular).fill(Color.accent))
                Text(title).font(.system(size: 17, weight: .semibold)).foregroundColor(.primary)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundColor(.muted)
            }
            .padding(.horizontal, 14).frame(height: 56).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Clipboard history and haptics, one card.
    private func settings(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $clipOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(copy.clipTitle).font(.system(size: 16, weight: .semibold))
                    Text(copy.clipDetail).font(.system(size: 14)).foregroundColor(.muted)
                }
            }
            Divider()
            Toggle(isOn: $periodOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(copy.periodTitle).font(.system(size: 16, weight: .semibold))
                    Text(copy.periodDetail).font(.system(size: 14)).foregroundColor(.muted)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(copy.hapticTitle).font(.system(size: 16, weight: .semibold))
                    Spacer()
                    Text(copy.hapticLevels[haptic]).font(.system(size: 15)).foregroundColor(.muted)
                }
                HStack(spacing: 12) {
                    Image(systemName: "iphone.slash").foregroundColor(.muted)
                    StepSlider(value: $haptic, steps: copy.hapticLevels.count)
                    Image(systemName: "iphone.radiowaves.left.and.right").foregroundColor(.muted)
                }
                .padding(.top, 6)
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
        }
        .tint(.accent).padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .swissCard()
    }

    private func privacy(_ copy: Copy) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "lock.fill").font(.system(size: 20)).foregroundColor(.darkCardFg).padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(copy.aboutTitle).font(.system(size: 17, weight: .semibold)).foregroundColor(.darkCardFg)
                Text(copy.about).font(.system(size: 15)).foregroundColor(.darkCardFg).lineSpacing(lineGap)
            }
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .swissCard(fill: .darkCard, border: .ink, width: 1.5)
    }


    private func tryIt(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(copy.tryTitle.uppercased()).font(.system(size: 13, weight: .semibold)).tracking(1.2)
                .foregroundColor(.muted)
            TextField(copy.tryHere, text: $text, axis: .vertical)
                .font(.system(size: 20))
                .lineLimit(2...5)
                .accessibilityIdentifier("try-field")
                .focused($typing)
                .tint(.ink)
                .padding(16)
                .background(RoundedRectangle(cornerRadius: Swiss.card, style: .circular).fill(Color.card))
                .overlay(RoundedRectangle(cornerRadius: Swiss.card, style: .circular)
                    .strokeBorder(typing ? Color.ink : Color.sep, lineWidth: typing ? 2 : Swiss.hairline))
        }
    }
}

private struct LanguageSwitch: View {
    @AppStorage("khmer", store: UserDefaults(suiteName: "group.com.hok.khmerswift")) private var khmer = true  // shared: the keyboard's tips follow it
    /// On the inverted hero the selected pill uses the hero foreground. On the page it uses accent.
    var onHero = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach([(true, "ខ្មែរ"), (false, "EN")], id: \.0) { isKhmer, label in
                let selected = khmer == isKhmer
                Text(label).font(.system(size: 15, weight: .semibold))
                    .foregroundColor(selected ? (onHero ? Color.hero : Color.accentFg) : (onHero ? Color.heroFg : Color.ink))
                    .padding(.horizontal, 14).frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: Swiss.thumb, style: .circular)
                        .fill(selected ? (onHero ? Color.heroFg : Color.accent) : Color.clear))
                    .contentShape(RoundedRectangle(cornerRadius: Swiss.thumb, style: .circular))
                    .onTapGesture { withAnimation(.snappy) { khmer = isKhmer } }
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: Swiss.control, style: .circular)
            .strokeBorder(onHero ? Color.heroFg : Color.ink, lineWidth: 1))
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

/// Eight pages: welcome, add the keyboard, five one-feature pages, try it. iOS can't tell if the keyboard is enabled, so nothing is detected.
private struct OnboardingView: View {
    let done: () -> Void
    @State private var page = 0
    @State private var text = ""
    @FocusState private var typing: Bool
    @AppStorage("khmer", store: UserDefaults(suiteName: "group.com.hok.khmerswift")) private var khmer = true  // shared: the keyboard's tips follow it
    private var lineGap: CGFloat { khmer ? 7 : 2 }
    private var last: Int { tour.count + 2 }  // welcome, the tour, setup, then try
    private let tour = tourShots

    var body: some View {
        let copy = khmer ? Copy.khmer : Copy.english
        VStack(spacing: 0) {
            HStack { Spacer(); LanguageSwitch() }.padding(.horizontal, 20).padding(.top, 12)
            TabView(selection: $page) {
                welcome(copy).tag(0)
                ForEach(Array(tour.enumerated()), id: \.offset) { i, item in
                    FeaturePage(image: item.image, ring: item.ring, title: copy.tour[i].title, detail: copy.tour[i].detail,
                                lineGap: lineGap, typed: i == 0 ? "knhom tov" : nil)
                        .tag(i + 1)
                }
                addKeyboard(copy).tag(tour.count + 1)  // after the features: seen what it does, then set it up, then try it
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
        ScrollView { SetupSteps(copy: copy, lineGap: lineGap).padding(.vertical, 16).padding(.bottom, 30) }
    }

    private func tryPage(_ copy: Copy) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.tryTitle).font(.system(size: 28, weight: .bold))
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

/// One feature: title, a line or two, and the keyboard screenshot as a card with a pulsing ring on what to look at.
private struct ShotBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>?
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

private struct FeaturePage: View {
    let image: String
    let ring: CGRect
    let title: String
    let detail: String
    let lineGap: CGFloat
    var typed: String? = nil
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.system(size: 28, weight: .bold))
            Text(detail).font(.system(size: 17)).foregroundColor(.muted).lineSpacing(lineGap)
            VStack(spacing: 0) {
                if let typed {  // the field above the keyboard: what was typed, marked as it is while composing
                    HStack(spacing: 1) {
                        Text(typed).font(.system(size: 17)).foregroundColor(.white).underline()
                        Rectangle().fill(Color(red: 0xF5 / 255, green: 0xF5 / 255, blue: 0xF5 / 255)).frame(width: 2, height: 22)
                        Spacer()
                    }
                    .padding(.horizontal, 14).frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: Swiss.card, style: .circular).fill(Color(red: 0x0D / 255, green: 0x0D / 255, blue: 0x0D / 255)))
                    .padding([.horizontal, .top], 10)
                }
                Image(image).resizable().aspectRatio(1179.0 / 770.0, contentMode: .fit)
                    .anchorPreference(key: ShotBounds.self, value: .bounds) { $0 }
                    .padding(.vertical, 6)
            }
            // the keyboard's own grey round the shot: the rounded corners cut that, never the edge keys
            .background(Color(red: 0x0D / 255, green: 0x0D / 255, blue: 0x0D / 255))
            .clipShape(RoundedRectangle(cornerRadius: Swiss.card, style: .circular))
            .overlay(RoundedRectangle(cornerRadius: Swiss.card, style: .circular).strokeBorder(Color.sep, lineWidth: Swiss.hairline))
            .overlayPreferenceValue(ShotBounds.self) { anchor in  // after the clip, so the pulsing ring is never cut
                GeometryReader { g in if let anchor { ringView(g[anchor]) } }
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

    private func ringView(_ shot: CGRect) -> some View {
        let r = CGRect(x: shot.minX + ring.minX * shot.width, y: shot.minY + ring.minY * shot.height,
                       width: ring.width * shot.width, height: ring.height * shot.height).insetBy(dx: -4, dy: -4)
        return RoundedRectangle(cornerRadius: 3.5, style: .circular)
            .stroke(Color.accent, lineWidth: 2)
            .frame(width: r.width, height: r.height)
            .scaleEffect(pulse ? 1.05 : 1).opacity(pulse ? 0.65 : 1)
            .position(x: r.midX, y: r.midY)
            .accessibilityHidden(true)
    }
}

/// Keyboard screenshot and the ring around what to look at (x, y, w, h as fractions of the image), per feature.
private let tourShots: [(image: String, ring: CGRect)] = [
    ("onboard-type", CGRect(x: 0.015, y: 0.045, width: 0.675, height: 0.14)),
    ("onboard-suggestions", CGRect(x: 0.705, y: 0.045, width: 0.132, height: 0.14)),
    ("onboard-layout", CGRect(x: 0.852, y: 0.045, width: 0.132, height: 0.14)),
    ("onboard-english", CGRect(x: 0.249, y: 0.814, width: 0.091, height: 0.166)),
]

private enum HomeSheet: Identifiable {
    case features, setup
    var id: Self { self }
}

/// The onboarding's feature pages as a swipeable carousel, with Next (Done on the last): the home screen's Features.
private struct FeatureCarousel: View {
    let copy: Copy
    let lineGap: CGFloat
    let close: () -> Void
    @State private var page = 0

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(Array(tourShots.enumerated()), id: \.offset) { i, item in
                    FeaturePage(image: item.image, ring: item.ring, title: copy.tour[i].title, detail: copy.tour[i].detail,
                                lineGap: lineGap, typed: i == 0 ? "knhom tov" : nil)
                        .padding(.bottom, 36)  // room for the page dots
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            Button {
                if page < tourShots.count - 1 { withAnimation { page += 1 } } else { close() }
            } label: {
                Text(page < tourShots.count - 1 ? copy.next : copy.done).font(.system(size: 18, weight: .bold))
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
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(copy.addKeyboard).font(.system(size: 28, weight: .bold)).padding(.bottom, 4)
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
            let knob: CGFloat = 26
            let span = g.size.width - knob
            let x = drag ?? CGFloat(value) / CGFloat(steps - 1) * span
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Swiss.thumb, style: .circular).fill(Color.track).frame(height: 4).padding(.horizontal, knob / 2)
                RoundedRectangle(cornerRadius: Swiss.thumb, style: .circular).fill(Color.accent).frame(width: x, height: 4).padding(.leading, knob / 2)
                ForEach(0..<steps, id: \.self) { i in
                    Circle().fill(CGFloat(i) / CGFloat(steps - 1) * span <= x + 0.5 ? Color.accent : Color.muted)
                        .frame(width: 8, height: 8)
                        .offset(x: CGFloat(i) / CGFloat(steps - 1) * span + knob / 2 - 4)
                }
                Circle().fill(Color.ink).frame(width: knob, height: knob)
                    .overlay(Circle().strokeBorder(Color.sep, lineWidth: Swiss.hairline))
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
        .frame(height: 30)
    }
}
