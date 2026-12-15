import SwiftUI
import UIKit

/**
 * Grandma's face in her tab-bar button, filling the whole circle, built from the designer's SVG in three
 * layers so she can blink: the face (`GrandmaFace`), her eyes (drawn here), and her glasses on top
 * (`GrandmaGlasses`). Now and then she blinks, and every so often she spins, to remind you she's there.
 * Rare on purpose: a blink every 9 to 15 seconds, a spin every 2 minutes, clockwise or anticlockwise at
 * random. Reduce Motion keeps the blink and drops the spin.
 */
struct GrandmaTabFace: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var closed = false
    @State private var turns = 0.0

    // Eye positions as fractions of the face, from the SVG's ellipses
    private static let eyes: [CGFloat] = [0.3458, 0.6368]
    private static let eyeY: CGFloat = 0.5615
    private static let eyeSize = CGSize(width: 0.0986, height: 0.2107)

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Image("GrandmaFace").resizable()
                ForEach(Self.eyes, id: \.self) { x in
                    ZStack {
                        // Magenta under the eye hides the outline of the hole while she blinks
                        Ellipse().fill(Palette.magenta)
                            .frame(width: Self.eyeSize.width * s * 1.2, height: Self.eyeSize.height * s * 1.1)
                        Ellipse().fill(.white)
                            .frame(width: Self.eyeSize.width * s, height: Self.eyeSize.height * s)
                            .scaleEffect(x: 1, y: closed ? 0.1 : 1, anchor: .center)
                    }
                    .position(x: x * s, y: Self.eyeY * s)
                }
                Image("GrandmaGlasses").resizable()
            }
            .frame(width: s, height: s)
            .rotationEffect(.degrees(turns * 360))
            .frame(width: g.size.width, height: g.size.height)
        }
        .accessibilityHidden(true)
        // Blinks: every 9 to 15 seconds, now and then twice
        .task {
            var count = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(demo ? 1.5 : Double.random(in: 9...15)))
                count += 1
                await blink()
                if Bool.random() && count % 3 == 0 { await blink() }
            }
        }
        // A spin every 2 minutes, either way round, then a blink
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(demo ? 4 : Self.spinEvery))
                guard !Task.isCancelled, !reduceMotion else { continue }
                withAnimation(.spring(duration: 0.9, bounce: 0.3)) { turns += Bool.random() ? 1 : -1 }
                try? await Task.sleep(for: .seconds(0.9))
                await blink()
            }
        }
    }

    /// Seconds between spins
    static let spinEvery: Double = 120
    /// `-blinkDemo YES`: a blink every 1.5s and a spin every 4s, for checking the animation
    private var demo: Bool { DebugLaunch.flag("blinkDemo") }

    private func blink() async {
        withAnimation(.easeIn(duration: 0.07)) { closed = true }
        try? await Task.sleep(for: .seconds(0.1))
        withAnimation(.easeOut(duration: 0.12)) { closed = false }
        try? await Task.sleep(for: .seconds(0.2))
    }
}

extension GrandmaIcon {
    private static let faceTag = 0x6A6D // marks the face view once it's in the button
    private static var host: UIHostingController<GrandmaTabFace>?

    /// Her button in the system tab bar: on iOS 26 the search-role tab is its own square view beside the
    /// main platter. SwiftUI can't reach a tab item's view, so it's found in UIKit's.
    static func buttonView() -> UIView? {
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return nil }
        func tabBar(_ v: UIView) -> UITabBar? {
            if let t = v as? UITabBar { return t }
            for s in v.subviews { if let t = tabBar(s) { return t } }
            return nil
        }
        guard let bar = tabBar(window) else { return nil }
        let square = bar.subviews.filter { !$0.isHidden && abs($0.bounds.width - $0.bounds.height) < 2 && $0.bounds.width > 30 }
        return square.first { String(describing: type(of: $0)).contains("Auxiliary") } ?? square.max { $0.frame.maxX < $1.frame.maxX }
    }

    /// Puts the animated face inside her tab button, filling it. It sits in the button's own view, so it
    /// moves and hides with the tab bar, and taps pass straight through to the button. Safe to call again:
    /// it does nothing when the face is already there. If the button can't be found, the static tab icon stays.
    static func installAnimatedFace() {
        guard let button = buttonView(), button.viewWithTag(faceTag) == nil else { return }
        let h = host ?? UIHostingController(rootView: GrandmaTabFace())
        host = h
        h.view.removeFromSuperview()
        h.safeAreaRegions = []
        h.view.backgroundColor = .clear
        h.view.tag = faceTag
        h.view.isUserInteractionEnabled = false
        h.view.accessibilityElementsHidden = true
        h.view.frame = button.bounds
        h.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        button.addSubview(h.view)
    }
}
