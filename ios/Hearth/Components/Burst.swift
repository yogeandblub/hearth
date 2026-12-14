import SwiftUI

/// One thing that bursts out: the sticker plus where it lands and how far it tilts
struct BurstItem: Identifiable {
    let id = UUID()
    let sticker: AnyView
    var offset: CGSize
    var tilt: Double
}

extension BurstItem {
    /// Spread stickers evenly around an ellipse, alternating tilt, so any list lands in a pleasing ring
    static func ring<V: View>(_ stickers: [V], rx: CGFloat, ry: CGFloat, start: Double = -100) -> [BurstItem] {
        let n = Double(max(stickers.count, 1))
        return stickers.enumerated().map { i, s in
            let even = i.isMultiple(of: 2)
            let degrees: Double = start + Double(i) / n * 360
            let a: Double = degrees * .pi / 180
            let wobble: CGFloat = even ? 1.0 : 0.93 // a little irregular, like stickers thrown by hand
            let x: CGFloat = CGFloat(cos(a)) * rx * wobble
            let y: CGFloat = CGFloat(sin(a)) * ry * wobble
            let lean: Double = Double(5 + (i * 7) % 9)
            return BurstItem(sticker: AnyView(s), offset: CGSize(width: x, height: y), tilt: even ? -lean : lean)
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

/// The household's avatar. Tap it and the stickers Grandma has awarded (up to five) burst out around it.
struct KitchenProfile: View {
    var name = "Your kitchen"
    var stickers: [Achievement]
    var earnedCount: Int
    @State private var open = DebugLaunch.flag("burst")

    var body: some View {
        VStack(spacing: Space.l) {
            Burst(items: BurstItem.ring(stickers.map { AchievementSticker(art: $0.art, size: 92) }, rx: 128, ry: 112, start: -90), open: $open) {
                Button { open.toggle() } label: {
                    ZStack {
                        // Soft rings radiating from the avatar
                        ForEach(1..<4) { r in
                            Circle().stroke(Color.hearthLine, lineWidth: 1).frame(width: 110 + CGFloat(r) * 44)
                                .opacity(open ? 0 : 1 - Double(r) * 0.25)
                        }
                        Circle().fill(Color.lilac).frame(width: 110)
                            .overlay(Image(systemName: "person.2.fill").font(.system(size: 38, weight: .semibold)).foregroundStyle(Color.hearthInk))
                            .overlay(Circle().strokeBorder(.white, lineWidth: 4))
                            .softShadow(1.2)
                    }
                    .animation(.easeOut(duration: 0.3), value: open)
                }
                .buttonStyle(.plain)
                .disabled(stickers.isEmpty)
                .accessibilityLabel(open ? "Hide stickers" : "Show your kitchen stickers")
            }
            .frame(height: 320)
            VStack(spacing: Space.xs) {
                Text(name).font(.hearthTitle)
                Text(earnedCount == 0 ? "NO STICKERS YET" : "\(earnedCount) STICKER\(earnedCount == 1 ? "" : "S") FROM GRANDMA").font(.hearthData)
            }
            .foregroundStyle(Color.hearthInk)
        }
    }
}
