import SwiftUI

/**
 * A store coupon under a discounted grocery, in the spirit of a printed coupon sheet: a dashed cut-out
 * edge, a little drawing of the product, and a bold coloured "SAVE" badge. There's no Clip button:
 * everyone wants the discount, so ticking the item off clips it, and `SavedPop` celebrates the saving.
 *
 * Badge colours follow the coupon sheet the designer shared (greens, purple, orange, teal, mustard),
 * leaving out its red and pink, which read as errors in Hearth.
 */
struct CouponTicket: View {
    let dealKey: String
    let deal: String
    let store: String

    var body: some View {
        let look = CouponLook.of(dealKey)
        HStack(spacing: Space.m) {
            ProductIcon(kind: look.icon).frame(width: 40, height: 40)
            badge(look.color, ink: look.ink)
            Text(store).font(.hearthCaption).foregroundStyle(Color.hearthInk).lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .background(
            RoundedRectangle(cornerRadius: Metrics.innerRadius, style: .continuous)
                .fill(Color.hearthCard)
                .overlay(RoundedRectangle(cornerRadius: Metrics.innerRadius, style: .continuous)
                    .strokeBorder(Color.hearthInk.opacity(0.45), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])))
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Coupon: \(deal) at \(store). It clips itself when you tick this off.")
    }

    /// "$4.00 off" reads as SAVE / $4.00; anything else ("2 for $6", "Buy one get one") is said as it is
    private func badge(_ color: Color, ink: Color) -> some View {
        let lower = deal.lowercased()
        let save = lower.contains(" off") ? deal.replacingOccurrences(of: " off", with: "", options: .caseInsensitive) : nil
        return VStack(alignment: .leading, spacing: 0) {
            if let save {
                Text("SAVE").font(.system(size: 11, weight: .black).width(.condensed))
                Text(save.uppercased()).font(.system(size: 20, weight: .black).width(.condensed)).monospacedDigit()
            } else {
                Text(deal.uppercased()).font(.system(size: 16, weight: .black).width(.condensed))
            }
        }
        .italic()
        .lineLimit(1).minimumScaleFactor(0.8)
        .foregroundStyle(ink)
        .padding(.horizontal, Space.s + 2).padding(.vertical, Space.xs + 1)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color))
    }
}

/// Which drawing and badge colour a deal gets
struct CouponLook {
    let icon: ProductIcon.Kind
    let color: Color
    var ink: Color = .white

    static let green = Color(red: 0.36, green: 0.58, blue: 0.24)
    static let purple = Color(red: 0.37, green: 0.20, blue: 0.53)
    static let orange = Color(red: 0.93, green: 0.50, blue: 0.16)
    static let teal = Color(red: 0.18, green: 0.53, blue: 0.62)
    static let mustard = Color(red: 0.93, green: 0.71, blue: 0.18)

    static func of(_ key: String) -> CouponLook {
        switch key {
        case "salmon", "fish": CouponLook(icon: .fish, color: orange)
        case "berries", "strawberries": CouponLook(icon: .berries, color: green)
        case "limes", "lemon", "lemons": CouponLook(icon: .citrus, color: green)
        case "coconut-milk", "tomatoes", "chickpeas", "black-beans": CouponLook(icon: .can(label: canLabel(key)), color: purple)
        case "yogurt", "milk", "feta": CouponLook(icon: .tub, color: teal)
        case "honey", "peanut-butter", "miso": CouponLook(icon: .jar, color: mustard, ink: Palette.indigo)
        default: CouponLook(icon: .bag, color: teal)
        }
    }

    private static func canLabel(_ key: String) -> Color {
        switch key {
        case "tomatoes": orange
        case "chickpeas": mustard
        case "black-beans": purple
        default: teal
        }
    }
}

/**
 * Small product drawings for coupons, made from plain shapes so they stay sharp at any size: flat
 * colours with an indigo outline, like the illustrated coupon sheet. Food is never tilted.
 */
struct ProductIcon: View {
    enum Kind: Equatable { case can(label: Color), jar, tub, fish, berries, citrus, bag }
    let kind: Kind

    private static let line = Palette.indigo
    private static let lw: CGFloat = 1.6

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let o = CGPoint(x: (size.width - s) / 2, y: (size.height - s) / 2)
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(x: o.x + x * s, y: o.y + y * s, width: w * s, height: h * s)
            }
            func shape(_ path: Path, _ fill: Color) {
                ctx.fill(path, with: .color(fill))
                ctx.stroke(path, with: .color(Self.line), lineWidth: Self.lw)
            }
            switch kind {
            case .can(let label):
                shape(Path(roundedRect: r(0.2, 0.12, 0.6, 0.78), cornerRadius: 0.06 * s), Color(white: 0.86))
                shape(Path(r(0.2, 0.3, 0.6, 0.4)), label)
                shape(Path(ellipseIn: r(0.2, 0.06, 0.6, 0.14)), Color(white: 0.94))
                ctx.stroke(Path(ellipseIn: r(0.38, 0.4, 0.24, 0.2)), with: .color(.white), lineWidth: Self.lw)
            case .jar:
                shape(Path(roundedRect: r(0.22, 0.08, 0.56, 0.16), cornerRadius: 0.04 * s), Palette.indigo)
                shape(Path(roundedRect: r(0.16, 0.22, 0.68, 0.7), cornerRadius: 0.14 * s), CouponLook.mustard)
                shape(Path(roundedRect: r(0.26, 0.42, 0.48, 0.3), cornerRadius: 0.04 * s), .white)
            case .tub:
                var tub = Path()
                tub.move(to: CGPoint(x: o.x + 0.14 * s, y: o.y + 0.32 * s))
                tub.addLine(to: CGPoint(x: o.x + 0.86 * s, y: o.y + 0.32 * s))
                tub.addLine(to: CGPoint(x: o.x + 0.76 * s, y: o.y + 0.9 * s))
                tub.addLine(to: CGPoint(x: o.x + 0.24 * s, y: o.y + 0.9 * s))
                tub.closeSubpath()
                shape(tub, .white)
                shape(Path(r(0.2, 0.48, 0.6, 0.2)), CouponLook.teal)
                shape(Path(roundedRect: r(0.1, 0.2, 0.8, 0.13), cornerRadius: 0.04 * s), CouponLook.teal)
            case .fish:
                var tail = Path()
                tail.move(to: CGPoint(x: o.x + 0.66 * s, y: o.y + 0.5 * s))
                tail.addLine(to: CGPoint(x: o.x + 0.94 * s, y: o.y + 0.28 * s))
                tail.addLine(to: CGPoint(x: o.x + 0.94 * s, y: o.y + 0.72 * s))
                tail.closeSubpath()
                shape(tail, CouponLook.orange)
                shape(Path(ellipseIn: r(0.06, 0.28, 0.66, 0.44)), CouponLook.orange)
                ctx.fill(Path(ellipseIn: r(0.18, 0.42, 0.08, 0.08)), with: .color(Self.line))
                ctx.stroke(Path { p in
                    p.move(to: CGPoint(x: o.x + 0.36 * s, y: o.y + 0.36 * s))
                    p.addQuadCurve(to: CGPoint(x: o.x + 0.36 * s, y: o.y + 0.64 * s), control: CGPoint(x: o.x + 0.44 * s, y: o.y + 0.5 * s))
                }, with: .color(.white), lineWidth: Self.lw)
            case .berries:
                let berry = Color(red: 0.27, green: 0.33, blue: 0.68)
                shape(Path(ellipseIn: r(0.08, 0.42, 0.4, 0.4)), berry)
                shape(Path(ellipseIn: r(0.52, 0.42, 0.4, 0.4)), berry)
                shape(Path(ellipseIn: r(0.3, 0.2, 0.4, 0.4)), berry)
                var leaf = Path()
                leaf.move(to: CGPoint(x: o.x + 0.5 * s, y: o.y + 0.22 * s))
                leaf.addQuadCurve(to: CGPoint(x: o.x + 0.78 * s, y: o.y + 0.06 * s), control: CGPoint(x: o.x + 0.56 * s, y: o.y + 0.02 * s))
                leaf.addQuadCurve(to: CGPoint(x: o.x + 0.5 * s, y: o.y + 0.22 * s), control: CGPoint(x: o.x + 0.74 * s, y: o.y + 0.24 * s))
                shape(leaf, CouponLook.green)
            case .citrus:
                shape(Path(ellipseIn: r(0.1, 0.1, 0.8, 0.8)), CouponLook.green)
                shape(Path(ellipseIn: r(0.2, 0.2, 0.6, 0.6)), Color(red: 0.84, green: 0.93, blue: 0.62))
                let c = CGPoint(x: o.x + 0.5 * s, y: o.y + 0.5 * s)
                for i in 0..<6 {
                    let a = Double(i) * .pi / 3
                    ctx.stroke(Path { p in
                        p.move(to: c)
                        p.addLine(to: CGPoint(x: c.x + cos(a) * 0.3 * s, y: c.y + sin(a) * 0.3 * s))
                    }, with: .color(.white), lineWidth: Self.lw)
                }
            case .bag:
                shape(Path(roundedRect: r(0.16, 0.3, 0.68, 0.6), cornerRadius: 0.08 * s), CouponLook.teal)
                ctx.stroke(Path { p in
                    p.move(to: CGPoint(x: o.x + 0.34 * s, y: o.y + 0.3 * s))
                    p.addCurve(to: CGPoint(x: o.x + 0.66 * s, y: o.y + 0.3 * s),
                               control1: CGPoint(x: o.x + 0.34 * s, y: o.y + 0.08 * s), control2: CGPoint(x: o.x + 0.66 * s, y: o.y + 0.08 * s))
                }, with: .color(Self.line), lineWidth: Self.lw)
            }
        }
        .accessibilityHidden(true)
    }
}

/**
 * The saving, celebrated: when a ticked item had a coupon, a copy of the coupon pops out in front of
 * the row, sparkles and coins burst around it, and "You saved $1.50" appears; then it floats off.
 * Shown above the list, so it carries on after the row itself has left. Each pop leans a little, at a
 * random angle between -5 and 5 degrees, like a coupon tossed down; then, like confetti settling, it
 * swells very slowly as it fades while the coins and sparkles drift outward and a little down.
 */
struct SavedPop: View {
    struct Moment: Identifiable, Equatable {
        let id = UUID()
        let dealKey: String
        let deal: String
        let store: String
        let amount: Double
        let frame: CGRect // where the coupon was, in global coordinates
    }
    let moment: Moment
    var done: () -> Void
    @State private var open = false
    @State private var leave = false
    /// This pop's lean, picked once: anywhere from -5 to 5 degrees
    @State private var tilt = Double.random(in: -5...5)
    /// The coins and sparkles, made once so they keep their identity while they drift
    @State private var bits: [BurstItem] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let local = geo.frame(in: .global)
            let center = CGPoint(x: moment.frame.midX - local.minX, y: moment.frame.midY - local.minY)
            Burst(items: bits, open: $open, overCenter: true) {
                VStack(spacing: Space.s) {
                    Label("You saved \(money(moment.amount))", systemImage: "sparkles")
                        .font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                        .padding(.horizontal, Space.l).padding(.vertical, Space.s)
                        .background(Capsule().fill(Color.mintTint))
                        .softShadow(0.6)
                        .scaleEffect(open ? 1 : 0.4)
                        .opacity(open ? 1 : 0)
                    CouponTicket(dealKey: moment.dealKey, deal: moment.deal, store: moment.store)
                        .frame(width: moment.frame.width)
                        .softShadow(1)
                        .scaleEffect(open ? 1.08 : 1)
                }
            }
            .rotationEffect(.degrees(open && !reduceMotion ? tilt : 0))
            // Leaving: it grows as it fades away
            .scaleEffect(leave && !reduceMotion ? 1.12 : 1)
            .opacity(leave ? 0 : 1)
            .position(x: center.x, y: center.y - 22)
        }
        .allowsHitTesting(false)
        .sensoryFeedback(.success, trigger: open)
        .task {
            bits = BurstItem.ring(Self.sparkles, rx: moment.frame.width * 0.62, ry: 74).map { var b = $0; b.tilt = 0; return b }
            AccessibilityNotification.Announcement("You saved \(money(moment.amount))").post()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) { open = true }
            try? await Task.sleep(for: .milliseconds(1500))
            // Fading like confetti: a long, gentle swell; the bits spread out and settle downward
            withAnimation(.easeOut(duration: 1.8)) {
                leave = true
                if !reduceMotion {
                    for i in bits.indices {
                        bits[i].offset = CGSize(width: bits[i].offset.width * 1.7, height: bits[i].offset.height * 1.5 + 36)
                        bits[i].tilt = Double.random(in: -40...40) // they're sparkles and coins, not food
                    }
                }
            }
            try? await Task.sleep(for: .milliseconds(1850))
            done()
        }
    }

    /// Coins and sparkles in the coupon sheet's colours (no red or pink)
    private static let sparkles: [AnyView] = [
        ("dollarsign.circle.fill", CouponLook.mustard), ("sparkle", CouponLook.green), ("star.fill", CouponLook.orange),
        ("dollarsign.circle.fill", CouponLook.green), ("sparkle", CouponLook.teal), ("star.fill", CouponLook.mustard),
        ("dollarsign.circle.fill", CouponLook.orange), ("sparkle", CouponLook.purple),
    ].map { symbol, color in
        AnyView(Image(systemName: symbol).font(.system(size: 22, weight: .bold)).foregroundStyle(color))
    }
}
