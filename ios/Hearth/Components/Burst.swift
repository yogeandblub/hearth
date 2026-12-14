import SwiftUI

/// A die-cut sticker: a coloured shape inside a thick white border, softly lifted off the page
struct Sticker: View {
    enum Shape { case round, pill }
    let title: String
    var detail: String? = nil
    var color: Color = Palette.sun
    var ink: Color = Palette.indigo
    var shape: Shape = .pill

    var body: some View {
        let outline = shape == .round ? AnyShape(Circle()) : AnyShape(Capsule())
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: shape == .round ? 15 : 14, weight: .heavy))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            if let detail { Text(detail).font(.hearthData) }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, shape == .round ? 10 : 14)
        .padding(.vertical, shape == .round ? 10 : 8)
        .frame(width: shape == .round ? 100 : nil, height: shape == .round ? 100 : nil)
        .background(outline.fill(color))
        .padding(4)
        .background(outline.fill(.white))
        .softShadow(1.4)
    }
}

/// One thing that bursts out: the sticker plus where it lands and how far it tilts
struct BurstItem: Identifiable {
    let id = UUID()
    let sticker: Sticker
    var offset: CGSize
    var tilt: Double
}

extension BurstItem {
    /// Spread stickers evenly around an ellipse, alternating tilt, so any list lands in a pleasing ring
    static func ring(_ stickers: [Sticker], rx: CGFloat, ry: CGFloat, start: Double = -100) -> [BurstItem] {
        let n = Double(max(stickers.count, 1))
        return stickers.enumerated().map { i, s in
            let even = i.isMultiple(of: 2)
            let degrees: Double = start + Double(i) / n * 360
            let a: Double = degrees * .pi / 180
            let wobble: CGFloat = even ? 1.0 : 0.93 // a little irregular, like stickers thrown by hand
            let x: CGFloat = CGFloat(cos(a)) * rx * wobble
            let y: CGFloat = CGFloat(sin(a)) * ry * wobble
            let lean: Double = Double(5 + (i * 7) % 9)
            return BurstItem(sticker: s, offset: CGSize(width: x, height: y), tilt: even ? -lean : lean)
        }
    }
}

/**
 * Stickers that burst out from behind `center` when `open` turns true, one after another on a bouncy
 * spring, and tuck back in when it turns false. With Reduce Motion on, they fade in place instead.
 */
struct Burst<Center: View>: View {
    let items: [BurstItem]
    @Binding var open: Bool
    /// false: stickers come out from behind the centre. true: they burst out of it and land on top.
    var overCenter = false
    @ViewBuilder var center: Center
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                let out = open || reduceMotion
                item.sticker
                    .offset(out ? item.offset : .zero)
                    .rotationEffect(.degrees(out ? item.tilt : 0))
                    .scaleEffect(open ? 1 : (reduceMotion ? 1 : 0.3))
                    .opacity(open ? 1 : 0)
                    .animation(animation(i), value: open)
                    .accessibilityHidden(!open)
                    .zIndex(overCenter ? 2 : 0)
            }
            center.zIndex(1)
        }
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.8), trigger: open)
    }

    private func animation(_ i: Int) -> Animation {
        if reduceMotion { return .easeOut(duration: 0.2) }
        // Out: staggered and bouncy. Back in: quicker, in reverse order, so they tuck behind the centre.
        return open
            ? .spring(response: 0.5, dampingFraction: 0.62).delay(Double(i) * 0.045)
            : .spring(response: 0.3, dampingFraction: 0.9).delay(Double(items.count - 1 - i) * 0.02)
    }
}

// MARK: - Uses

/// The household's avatar. Tap it and the stickers Grandma has awarded burst out around it.
struct KitchenProfile: View {
    var name = "Your kitchen"
    var stickers: [Sticker] = KitchenProfile.sampleStickers
    @State private var open = DebugLaunch.flag("burst")

    var body: some View {
        VStack(spacing: 18) {
            Burst(items: BurstItem.ring(stickers, rx: 136, ry: 118, start: -90), open: $open) {
                Button { open.toggle() } label: {
                    ZStack {
                        // Soft rings radiating from the avatar
                        ForEach(1..<4) { r in
                            Circle().stroke(Color.hearthLine, lineWidth: 1).frame(width: 110 + CGFloat(r) * 44)
                                .opacity(open ? 0 : 1 - Double(r) * 0.25)
                        }
                        Circle().fill(Color.lilac).frame(width: 110)
                            .overlay(Image(systemName: "person.2.fill").font(.system(size: 38, weight: .semibold)).foregroundStyle(Palette.indigo))
                            .overlay(Circle().strokeBorder(.white, lineWidth: 4))
                            .softShadow(1.2)
                    }
                    .animation(.easeOut(duration: 0.3), value: open)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(open ? "Hide stickers" : "Show your kitchen stickers")
            }
            .frame(height: 330)
            VStack(spacing: 4) {
                Text(name).font(.hearthTitle)
                Text("\(stickers.count) STICKERS FROM GRANDMA").font(.hearthData)
            }
            .foregroundStyle(Color.hearthInk)
        }
    }

    static let sampleStickers: [Sticker] = [
        Sticker(title: "Zero-waste week", detail: "#3", color: Palette.mint, shape: .round),
        Sticker(title: "Use-it-up hero", detail: "#12", color: Palette.tangerine, shape: .round),
        Sticker(title: "Under budget", detail: "x4", color: Palette.sun, shape: .round),
        Sticker(title: "Weeknight wizard", detail: "#7", color: Palette.indigo, ink: .white, shape: .round),
        Sticker(title: "Grandma's pick", detail: "#1", color: Color(hex: 0xFCE6F0), shape: .round),
    ]
}
