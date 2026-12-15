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
        }
    }

    /// Asks the engine when the test bundle has the data. Otherwise the bar shows marked sample words.
    private func loadSuggestions(_ input: String) -> (words: [String], live: Bool) {
        let sample = (words: ["កដា", "ក្តា"], live: false)
        guard let dir = dataDir() else { return sample }
        let engine = Engine(dataDir: dir, userDir: nil)
        guard engine.loaded else { return sample }
        let words = Array(engine.suggest(input, 2).prefix(2))
        return words.isEmpty ? sample : (words, true)
    }

    private func dataDir() -> String? {
        let bundle = Bundle(for: KeyboardShotTests.self)
        if let url = bundle.url(forResource: "data", withExtension: nil) { return url.path }
        let nested = (bundle.resourcePath ?? "") + "/data"
        return FileManager.default.fileExists(atPath: nested + "/lexicon.tsv") ? nested : nil
    }

    func testFlipRestylesWithoutReloading() {
        XCTAssertEqual(KeyboardChrome.resolve(keyboard: .dark, screen: .light), .dark)
        XCTAssertEqual(KeyboardChrome.resolve(keyboard: .light, screen: .dark), .light)
        XCTAssertEqual(KeyboardChrome.resolve(keyboard: .default, screen: .dark), .dark)
        XCTAssertEqual(KeyboardChrome.resolve(keyboard: .default, screen: .light), .light)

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

    private func attach(_ image: UIImage, _ name: String) {
        let att = XCTAttachment(image: image)
        att.name = name
        att.lifetime = .keepAlways
        add(att)
    }

    private func render(style: UIUserInterfaceStyle, typed: String, suggestions: [String]) -> (image: UIImage, window: UIWindow, host: UIHostingController<KeyboardView>) {
        let model = KeyboardModel()
        model.metrics = .phone
        model.typed = typed
        model.suggestions = suggestions
        model.needsGlobe = false
        model.mode = "ខ"
        model.layout = .sing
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
            onEmoji: { _ in },
            onClip: { _ in },
            onClearClips: {},
            onPinClip: { _ in },
            onHold: { _ in },
            onSearch: {},
            onGlobe: {},
            onLetters: {},
            onDelete: {})
        let host = UIHostingController(rootView: root)
        let size = CGSize(width: 390, height: model.height)
        host.overrideUserInterfaceStyle = style
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.overrideUserInterfaceStyle = style
        window.backgroundColor = KeyStyle.trayUI
        window.rootViewController = host
        if window.windowScene == nil {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            window.windowScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        }
        window.makeKeyAndVisible()
        host.overrideUserInterfaceStyle = style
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
