import SwiftUI
import UIKit
import XCTest

/// Renders the keyboard view in the simulator. The system keyboard is captured separately by the UI test.
@MainActor
final class KeyboardShotTests: XCTestCase {
    func testLightAndDarkAtRestAndWithKda() {
        let sample = loadSuggestions("kda")
        let cases: [(UIUserInterfaceStyle, String, String)] = [
            (.light, "khmerswift-light-rest", ""),
            (.dark, "khmerswift-dark-rest", ""),
            (.light, "khmerswift-light-kda", "kda"),
            (.dark, "khmerswift-dark-kda", "kda"),
        ]
        for (style, name, typed) in cases {
            let image = render(style: style, typed: typed, suggestions: typed.isEmpty ? [] : sample.words).image
            let att = XCTAttachment(image: image)
            att.name = (sample.live || typed.isEmpty) ? name : name + "-sample"
            att.lifetime = .keepAlways
            add(att)
            if typed.isEmpty { assertBottomRow(image, style: style) }
        }
    }

    /// The bottom row is 123, space, return. The point that used to be the emoji key is now the space bar.
    private func assertBottomRow(_ image: UIImage, style: UIUserInterfaceStyle) {
        let keys = KeyLayout.keys(width: 390, page: .letters, upper: true, globe: false)
        let page = keys.first { $0.action == .page }!
        let space = keys.first { $0.action == .space }!
        let spot = CGPoint(x: page.rect.maxX + 20, y: space.rect.midY)
        XCTAssertGreaterThan(space.rect.minX, page.rect.maxX)
        XCTAssertLessThan(spot.x, space.rect.maxX)
        let rgb = pixel(image, spot)
        if style == .dark {
            XCTAssertEqual(rgb.0, 61, accuracy: 8, "dark space was \(rgb)")
        } else {
            XCTAssertGreaterThan(rgb.0, 240, "light space was \(rgb)")
        }
    }

    /// The count button sits in the bar, and the open list covers the keys, in both appearances.
    /// The keys stay laid out underneath the list. Touches on the list do not reach them.
    func testSuggestionCountAndOpenList() {
        let sample = loadSuggestions("knhom tov", limit: 9)
        let words = sample.words
        XCTAssertGreaterThan(words.count, 2)
        let model = KeyboardModel()
        model.metrics = .phone
        model.typed = "knhom tov"
        model.suggestions = words
        model.showAll = true
        let keys = model.keys(width: 390)
        XCTAssertTrue(keys.contains { $0.action == .space })
        XCTAssertTrue(keys.contains { $0.action == .backspace })

        let cases: [(UIUserInterfaceStyle, String)] = [
            (.light, "khmerswift-light"),
            (.dark, "khmerswift-dark"),
        ]
        for (style, name) in cases {
            let closed = render(style: style, typed: "knhom tov", suggestions: words, showAll: false).image
            let open = render(style: style, typed: "knhom tov", suggestions: words, showAll: true).image
            let suffix = sample.live ? "" : "-sample"
            attach(closed, name + "-suggestions" + suffix)
            attach(open, name + "-suggestion-list" + suffix)
            assertCountButton(closed, style: style)
            assertCountButton(open, style: style)
            assertListIsEdgeToEdge(open, style: style)
            assertListCoversKeys(open, differsFrom: closed)
        }
    }

    /// The count control keeps its number and has no key-colored fill. The bar behind it is the tray.
    private func assertCountButton(_ image: UIImage, style: UIUserInterfaceStyle) {
        let cap = (330..<385).contains { x in
            let rgb = pixel(image, CGPoint(x: CGFloat(x), y: 6))
            if style == .dark { return abs(rgb.0 - 61) < 10 && abs(rgb.1 - 61) < 10 }
            return rgb.0 > 250 && rgb.1 > 250 && rgb.2 > 250
        }
        XCTAssertFalse(cap, "the count control still has a key fill")
        let glyph = (320..<386).contains { x in
            let rgb = pixel(image, CGPoint(x: CGFloat(x), y: 22))
            if style == .dark { return rgb.0 > 200 }
            return rgb.0 < 40
        }
        XCTAssertTrue(glyph, "the count number was not drawn in the bar")
    }

    /// The open list meets both edges. A card would leave the tray in the side inset and a key fill inside it.
    private func assertListIsEdgeToEdge(_ image: UIImage, style: UIUserInterfaceStyle) {
        let edge = pixel(image, CGPoint(x: 2, y: 80))
        let inner = pixel(image, CGPoint(x: 8, y: 80))
        if style == .dark {
            XCTAssertLessThan(edge.0, 40, "list edge was \(edge)")
            XCTAssertLessThan(inner.0, 40, "list inset was \(inner)")
        } else {
            XCTAssertEqual(edge.0, 223, accuracy: 14, "list edge was \(edge)")
            XCTAssertEqual(inner.0, 223, accuracy: 14, "list inset was \(inner)")
            XCTAssertLessThan(inner.0, 245, "list still looks like a white card")
        }
    }

    /// The list fill is the key color, so the middle of a cap stays the same. These points are the letters on the caps.
    private func assertListCoversKeys(_ open: UIImage, differsFrom closed: UIImage) {
        let probes = [
            CGPoint(x: 26, y: 71), CGPoint(x: 175, y: 69), CGPoint(x: 364, y: 70),
            CGPoint(x: 156, y: 123), CGPoint(x: 307, y: 128), CGPoint(x: 83, y: 178),
        ]
        let changed = probes.contains { point in
            let p = pixel(open, point)
            let q = pixel(closed, point)
            return abs(p.0 - q.0) > 8 || abs(p.1 - q.1) > 8 || abs(p.2 - q.2) > 8
        }
        XCTAssertTrue(changed, "the open list did not change the key area")
    }

    /// Asks the engine when the test bundle has the data. Otherwise the bar shows marked sample words.
    private func loadSuggestions(_ input: String, limit: Int = 2) -> (words: [String], live: Bool) {
        let sample = limit > 2
            ? (words: ["ខ្ញុំទៅ", "ខ្ញុំទៅង", "ខ្ញុំទៅរ", "ខ្ញុំទៅស", "ខ្ញុំទៅល", "ខ្ញុំទៅវ", "ខ្ញុំទៅព", "ខ្ញុំទៅម", "ខ្ញុំទៅយ"], live: false)
            : (words: ["កដា", "ក្តា"], live: false)
        guard let dir = dataDir() else { return sample }
        let engine = Engine(dataDir: dir, userDir: nil)
        guard engine.loaded else { return sample }
        let words = Array(engine.suggest(input, limit).prefix(limit))
        return words.isEmpty ? sample : (words, true)
    }

    private func dataDir() -> String? {
        let bundle = Bundle(for: KeyboardShotTests.self)
        if let url = bundle.url(forResource: "data", withExtension: nil) { return url.path }
        let nested = (bundle.resourcePath ?? "") + "/data"
        return FileManager.default.fileExists(atPath: nested + "/lexicon.tsv") ? nested : nil
    }

    /// The active language toggle is a filled pill, full strength, in both appearances.
    func testActiveToggleFill() {
        let light = render(style: .light, typed: "", suggestions: [], layout: .khmer).image
        let dark = render(style: .dark, typed: "", suggestions: [], layout: .khmer).image
        attach(light, "khmerswift-light-toggle")
        attach(dark, "khmerswift-dark-toggle")
        // Left of the ក glyph, inside the pill. The button starts after EN and a 2 pt inset.
        let spot = CGPoint(x: 56, y: 26)
        let lightFill = pixel(light, spot)
        let darkFill = pixel(dark, spot)
        XCTAssertEqual(lightFill.0, 229, accuracy: 8, "light toggle fill was \(lightFill)")
        XCTAssertEqual(lightFill.1, 229, accuracy: 8)
        XCTAssertEqual(lightFill.2, 234, accuracy: 8)
        XCTAssertEqual(darkFill.0, 58, accuracy: 8, "dark toggle fill was \(darkFill)")
        XCTAssertEqual(darkFill.1, 58, accuracy: 8)
        XCTAssertEqual(darkFill.2, 60, accuracy: 8)
    }

    func testFlipRestylesWithoutReloading() {
        XCTAssertEqual(KeyboardChrome.resolve(keyboard: .dark, trait: .light), .dark)
        XCTAssertEqual(KeyboardChrome.resolve(keyboard: .light, trait: .dark), .light)
        XCTAssertEqual(KeyboardChrome.resolve(keyboard: .default, trait: .dark), .dark)
        XCTAssertEqual(KeyboardChrome.resolve(keyboard: .default, trait: .light), .light)
        XCTAssertEqual(KeyboardChrome.resolve(keyboard: .default, trait: .unspecified), .unspecified)

        let made = render(style: .light, typed: "", suggestions: [])
        let before = made.image
        attach(before, "khmerswift-before-flip")
        made.window.overrideUserInterfaceStyle = .dark
        made.host.overrideUserInterfaceStyle = .dark
        made.host.view.backgroundColor = KeyStyle.trayUI
        made.host.view.setNeedsLayout()
        made.window.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        let after = snapshot(made.window)
        attach(after, "khmerswift-after-flip")

        let key = CGPoint(x: 23, y: 72)
        let lightKey = pixel(before, key)
        let darkKey = pixel(after, key)
        XCTAssertGreaterThan(lightKey.0, 240, "light key was \(lightKey)")
        XCTAssertEqual(darkKey.0, 61, accuracy: 8, "dark key was \(darkKey)")
        XCTAssertLessThan(darkKey.0, 80)
        let top = CGPoint(x: before.size.width / 2, y: 8)
        let lightTop = pixel(before, top)
        let darkTop = pixel(after, top)
        XCTAssertGreaterThan(lightTop.0, 200, "light top was \(lightTop)")
        XCTAssertLessThan(darkTop.0, 40, "dark top was \(darkTop)")
    }

    /// Settings leaves keyboardAppearance at .default. Only the view trait flips, the way a system appearance change does.
    func testDefaultAppearanceFollowsTheTraitAndBack() {
        let made = render(style: .light, typed: "", suggestions: [], followTrait: true)
        let before = made.image
        attach(before, "khmerswift-default-light")

        made.window.overrideUserInterfaceStyle = .dark
        applyDefaultAppearance(made.window, made.host)
        let dark = snapshot(made.window)
        attach(dark, "khmerswift-default-dark")

        made.window.overrideUserInterfaceStyle = .light
        applyDefaultAppearance(made.window, made.host)
        let back = snapshot(made.window)
        attach(back, "khmerswift-default-light-again")

        let key = CGPoint(x: 23, y: 72)
        let lightKey = pixel(before, key)
        let darkKey = pixel(dark, key)
        let backKey = pixel(back, key)
        XCTAssertGreaterThan(lightKey.0, 240, "light key was \(lightKey)")
        XCTAssertEqual(darkKey.0, 61, accuracy: 8, "dark key was \(darkKey)")
        XCTAssertGreaterThan(backKey.0, 240, "key after returning to light was \(backKey)")
    }

    /// `.default` copies the window trait onto the hosting controller. It does not pass `.dark` as a keyboard appearance.
    private func applyDefaultAppearance(_ window: UIWindow, _ host: UIHostingController<KeyboardView>) {
        let style = KeyboardChrome.resolve(keyboard: .default, trait: window.traitCollection.userInterfaceStyle)
        host.overrideUserInterfaceStyle = style
        host.view.backgroundColor = KeyStyle.trayUI
        host.view.setNeedsLayout()
        window.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }

    private func attach(_ image: UIImage, _ name: String) {
        let att = XCTAttachment(image: image)
        att.name = name
        att.lifetime = .keepAlways
        add(att)
    }

    private func render(style: UIUserInterfaceStyle, typed: String, suggestions: [String], followTrait: Bool = false, showAll: Bool = false, layout: Composer.Layout = .sing) -> (image: UIImage, window: UIWindow, host: UIHostingController<KeyboardView>) {
        let model = KeyboardModel()
        model.metrics = .phone
        model.typed = typed
        model.suggestions = suggestions
        model.showAll = showAll
        model.needsGlobe = false
        model.mode = "ខ"
        model.layout = layout
        model.canToggle = typed.isEmpty
        model.canSwitch = typed.isEmpty
        model.hint = typed.isEmpty ? BarHint.text(khmer: false) : nil
        model.shift = typed.isEmpty ? .once : .off  // an empty sentence field is shifted, like the system keyboard
        model.returnLabel = "return"
        model.returnEnabled = true
        let root = KeyboardView(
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
        let host = UIHostingController(rootView: root)
        let size = CGSize(width: 390, height: model.height)
        host.overrideUserInterfaceStyle = followTrait ? .unspecified : style
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.overrideUserInterfaceStyle = style
        window.backgroundColor = KeyStyle.trayUI
        window.rootViewController = host
        if window.windowScene == nil {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            window.windowScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        }
        window.makeKeyAndVisible()
        if followTrait {
            host.overrideUserInterfaceStyle = KeyboardChrome.resolve(keyboard: .default, trait: window.traitCollection.userInterfaceStyle)
        } else {
            host.overrideUserInterfaceStyle = style
        }
        host.view.frame = window.bounds
        // On iOS 26 the keyboard view is clear so the system tray shows through.
        // This test window has no system tray. Paint the hosting view with the tray color.
        host.view.backgroundColor = KeyStyle.trayUI
        host.view.isOpaque = true
        host.view.setNeedsLayout()
        window.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        return (snapshot(window), window, host)
    }

    private func snapshot(_ window: UIWindow) -> UIImage {
        let view = window.rootViewController?.view ?? window
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = true
        let bounds = CGRect(origin: .zero, size: window.bounds.size)
        return UIGraphicsImageRenderer(size: bounds.size, format: format).image { ctx in
            CATransaction.flush()
            if !view.drawHierarchy(in: bounds, afterScreenUpdates: true) {
                view.layer.render(in: ctx.cgContext)
            }
        }
    }

    private func pixel(_ image: UIImage, _ point: CGPoint) -> (CGFloat, CGFloat, CGFloat) {
        guard let cg = image.cgImage else { return (0, 0, 0) }
        let x = min(max(Int(point.x * image.scale), 0), cg.width - 1)
        let y = min(max(Int(point.y * image.scale), 0), cg.height - 1)
        guard let one = cg.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)) else { return (0, 0, 0) }
        var data = [UInt8](repeating: 0, count: 4)
        let space = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return (0, 0, 0) }
        ctx.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (CGFloat(data[0]), CGFloat(data[1]), CGFloat(data[2]))
    }
}
