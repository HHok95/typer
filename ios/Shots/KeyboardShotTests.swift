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
            let image = render(style: style, typed: typed, suggestions: typed.isEmpty ? [] : sample.words)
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

    private func render(style: UIUserInterfaceStyle, typed: String, suggestions: [String]) -> UIImage {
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
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.frame = window.bounds
        host.view.backgroundColor = KeyStyle.trayUI
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
    }
}
