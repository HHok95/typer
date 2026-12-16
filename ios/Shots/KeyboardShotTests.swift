import SwiftUI
import UIKit
import XCTest

/// Renders the keyboard view in the simulator. The system keyboard is captured separately by the UI test.
@MainActor
final class KeyboardShotTests: XCTestCase {
    func testIdleLightAndDark() {
        let cases: [(UIUserInterfaceStyle, String)] = [
            (.light, "khmerswift-light-idle"),
            (.dark, "khmerswift-dark-idle"),
        ]
        for (style, name) in cases {
            let image = render(style: style, typed: "", suggestions: [], width: 393, clipboard: true).image
            attach(image, name)
            assertBottomRow(image, style: style, width: 393)
        }
    }

    /// The bottom row is 123, space, return. The point that used to be the emoji key is now the space bar.
    private func assertBottomRow(_ image: UIImage, style: UIUserInterfaceStyle, width: CGFloat = 390) {
        let keys = KeyLayout.keys(width: width, page: .letters, upper: true, globe: false)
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

    /// Typing at 393 and at 375, then the open card, in both appearances.
    func testTypingAndOpenList() {
        let wide = ["កដា", "ក្តា", "កដ"]
        let tight = ["ខ្ញុំទៅផ្ទះវិញហើយ", "ខ្ញុំទៅ", "ទៅ", "ផ្ទះ", "វិញ", "ហើយ", "ណាស់", "មែន", "ទេ"]
        let cases: [(UIUserInterfaceStyle, String)] = [
            (.light, "khmerswift-light"),
            (.dark, "khmerswift-dark"),
        ]
        for (style, name) in cases {
            let at393 = render(style: style, typed: "kda", suggestions: wide, width: 393).image
            let at375 = render(style: style, typed: "knhom tov", suggestions: tight, width: 375).image
            let open = render(style: style, typed: "knhom tov", suggestions: tight, showAll: true, width: 393).image
            attach(at393, name + "-typing-393")
            attach(at375, name + "-typing-375")
            attach(open, name + "-suggestion-list")
            assertCountButton(at393, style: style)
            assertCountButton(at375, style: style)
            assertTopCandidateStaysFullSize(at375, word: tight[0], style: style)
            assertListIsACard(open, style: style, width: 393)
        }
    }

    /// The count chip sits on the left. It keeps its number and has no key-colored fill.
    private func assertCountButton(_ image: UIImage, style: UIUserInterfaceStyle) {
        let cap = (4..<44).contains { x in
            let rgb = pixel(image, CGPoint(x: CGFloat(x), y: 8))
            if style == .dark { return abs(rgb.0 - 61) < 10 && abs(rgb.1 - 61) < 10 }
            return rgb.0 > 250 && rgb.1 > 250 && rgb.2 > 250
        }
        XCTAssertFalse(cap, "the count chip still has a key fill")
        let glyph = (4..<48).contains { x in
            let rgb = pixel(image, CGPoint(x: CGFloat(x), y: 26))
            if style == .dark { return rgb.0 > 200 }
            return rgb.0 < 40
        }
        XCTAssertTrue(glyph, "the count number was not drawn on the left of the bar")
    }

    /// The long top candidate stays at 17 pt. A scaled word is much narrower than the measured text.
    private func assertTopCandidateStaysFullSize(_ image: UIImage, word: String, style: UIUserInterfaceStyle) {
        let font = UIFont.systemFont(ofSize: SuggestionBar.candidatePointSize)
        let full = ceil((word as NSString).size(withAttributes: [.font: font]).width)
        let ink = rightmostGlyphRun(image, style: style)
        XCTAssertGreaterThanOrEqual(ink, full * 0.85, "top candidate ink \(ink) is below the 17 pt width \(full)")
    }

    /// Width, in points, of the rightmost run of suggestion-bar glyphs. Gaps of 8 pt or less stay one run.
    private func rightmostGlyphRun(_ image: UIImage, style: UIUserInterfaceStyle) -> CGFloat {
        let width = Int(image.size.width)
        let ys: [CGFloat] = [18, 22, 26, 30, 34]
        var hit = Array(repeating: false, count: width)
        for x in 0..<width {
            for y in ys {
                let rgb = pixel(image, CGPoint(x: CGFloat(x), y: y))
                let glyph = style == .dark ? rgb.0 > 200 : rgb.0 < 40
                if glyph {
                    hit[x] = true
                    break
                }
            }
        }
        var runs: [(Int, Int)] = []
        var start: Int?
        var last: Int?
        for x in 0..<width {
            if hit[x] {
                if start == nil { start = x }
                last = x
            } else if let s = start, let end = last, x - end > 8 {
                runs.append((s, end))
                start = nil
                last = nil
            }
        }
        if let s = start, let end = last { runs.append((s, end)) }
        guard let run = runs.last else { return 0 }
        return CGFloat(run.1 - run.0 + 1)
    }

    /// The open list is a card on the left. The key gap on the right stays the tray.
    private func assertListIsACard(_ image: UIImage, style: UIUserInterfaceStyle, width: CGFloat) {
        let frame = SuggestionList.frame(metrics: .phone, keyboardHeight: KeyMetrics.phone.height(extraRow: false), width: width)
        let inside = pixel(image, CGPoint(x: frame.maxX - 12, y: frame.minY + 52))
        let outside = pixel(image, CGPoint(x: min(width - 20, frame.maxX + 40), y: 98))
        if style == .dark {
            XCTAssertEqual(inside.0, 61, accuracy: 12, "card fill was \(inside)")
            XCTAssertLessThan(outside.0, 40, "the right side was covered \(outside)")
        } else {
            XCTAssertGreaterThan(inside.0, 245, "card fill was \(inside)")
            XCTAssertEqual(outside.0, 223, accuracy: 16, "the right side was covered \(outside)")
        }
        XCTAssertLessThan(frame.maxX, width * 0.65)
    }

    /// The active language toggle is a filled pill, full strength, in both appearances.
    func testActiveToggleFill() {
        let light = render(style: .light, typed: "", suggestions: [], layout: .khmer).image
        let dark = render(style: .dark, typed: "", suggestions: [], layout: .khmer).image
        attach(light, "khmerswift-light-toggle")
        attach(dark, "khmerswift-dark-toggle")
        // Left of the ក glyph, inside the white pill. EN is the first 44 pt.
        let spot = CGPoint(x: 54, y: 14)
        let lightFill = pixel(light, spot)
        let darkFill = pixel(dark, spot)
        XCTAssertEqual(lightFill.0, 255, accuracy: 8, "light toggle fill was \(lightFill)")
        XCTAssertEqual(lightFill.1, 255, accuracy: 8)
        XCTAssertEqual(lightFill.2, 255, accuracy: 8)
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

    private func render(style: UIUserInterfaceStyle, typed: String, suggestions: [String], followTrait: Bool = false, showAll: Bool = false, layout: Composer.Layout = .sing, width: CGFloat = 390, clipboard: Bool = false) -> (image: UIImage, window: UIWindow, host: UIHostingController<KeyboardView>) {
        let model = KeyboardModel()
        model.metrics = .phone
        model.typed = typed
        model.suggestions = suggestions
        model.showAll = showAll
        model.needsGlobe = false
        model.clipboardAllowed = clipboard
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
        let size = CGSize(width: width, height: model.height)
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
