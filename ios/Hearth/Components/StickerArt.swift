import SwiftUI

/**
 * Grandma's achievement stickers, drawn like produce labels: a die-cut white edge, a bold coloured shape,
 * an inner ring, a little picture, a name curving around the top and a code at the bottom
 * (sometimes a barcode). Bright on purpose: they're collectibles, so they keep their colours in dark mode.
 * Sticker colours never include magenta; that stays Grandma's.
 */
struct StickerArt: Hashable {
    enum Shape: Hashable { case round, oval, tall, lemon, tag }
    enum Ink: Hashable {
        case banana, sky, leaf, tomato, plum, sun, mint, tangerine, indigo, white
        var color: Color {
            switch self {
            case .banana: Color(hex: 0xFFD93B)
            case .sky: Color(hex: 0x2F7FE0)
            case .leaf: Color(hex: 0x2E9A52)
            case .tomato: Color(hex: 0xF0442E)
            case .plum: Color(hex: 0x6A3FB0)
            case .sun: Palette.sun
            case .mint: Palette.mint
            case .tangerine: Palette.tangerine
            case .indigo: Palette.indigo
            case .white: .white
            }
        }
    }
    let shape: Shape
    let fill: Ink
    let ring: Ink
    let ink: Ink
    let symbol: String
    let arc: String
    let code: String
    var barcode = false

    /// Width and height at size 1; stickers scale from a 120pt base
    var aspect: CGSize {
        switch shape {
        case .round: CGSize(width: 1, height: 1)
        case .oval: CGSize(width: 1, height: 0.86)
        case .tall: CGSize(width: 0.72, height: 1.1)
        case .lemon: CGSize(width: 1.12, height: 0.86)
        case .tag: CGSize(width: 0.86, height: 1)
        }
    }
}

/// One achievement sticker. `locked` draws an empty die-cut outline with how far along you are.
struct AchievementSticker: View {
    let art: StickerArt
    var size: CGFloat = 120
    var locked = false

    var body: some View {
        let w = size * art.aspect.width, h = size * art.aspect.height
        let outline = StickerOutline(shape: art.shape)
        Group {
            if locked {
                outline.fill(Color.hearthCard.opacity(0.6))
                    .overlay(outline.inset(by: size * 0.06).stroke(Color.hearthInk.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])))
                    .overlay(Image(systemName: art.symbol).font(.system(size: size * 0.24, weight: .bold)).foregroundStyle(Color.hearthInk.opacity(0.35)))
            } else {
                ZStack {
                    outline.fill(.white)                                     // die-cut edge
                    outline.inset(by: size * 0.045).fill(art.fill.color)      // the label
                    outline.inset(by: size * 0.11).stroke(art.ring.color, lineWidth: size * 0.025) // inner ring
                    face(w: w, h: h)
                }
                .softShadow(1.2)
            }
        }
        .frame(width: w, height: h)
        .accessibilityHidden(true)
    }

    /// Everything inside the inner ring: the name arcs under its top edge, the code sits above its bottom edge
    private func face(w: CGFloat, h: CGFloat) -> some View {
        let ink = art.ink.color
        let ringInset = size * 0.11 + size * 0.025          // inner edge of the ring
        let pad = size * 0.035
        // A flatter arc on wide shapes so the name follows the ring instead of cutting through it
        let radius: CGFloat = switch art.shape {
            case .round: w * 0.33
            case .tall: w * 0.3
            case .tag: w * 0.4
            case .oval, .lemon: w * 0.62
        }
        // Letters about 0.68 em wide; shrink the type so the name never spans more than ~150 degrees
        let maxSpan = 150.0 * .pi / 180
        let short = art.shape == .oval || art.shape == .lemon
        let fontSize = min(size * (short ? 0.085 : 0.095), maxSpan * radius / (Double(max(art.arc.count, 1)) * 0.68))
        let letterAngle = fontSize * 0.68 / radius * 180 / .pi
        let nameY = -(h / 2 - ringInset - pad - fontSize * 0.6) // centre of the letters at the top
        let codeSize = size * 0.068
        let bottomInset = ringInset + pad * (short ? 0.6 : 1)

        return ZStack {
            CurvedText(text: art.arc, font: .system(size: fontSize, weight: .heavy), radius: radius, letterAngle: letterAngle)
                .foregroundStyle(ink)
                .offset(y: nameY + radius)
            Circle().fill(art.ring.color.opacity(art.ring == .white ? 0.25 : 1))
                .frame(width: size * (short ? 0.22 : 0.32), height: size * (short ? 0.22 : 0.32))
                .overlay(Image(systemName: art.symbol).font(.system(size: size * (short ? 0.11 : 0.16), weight: .bold))
                    .foregroundStyle(art.ring == .white ? ink : (art.fill == .white ? .white : art.fill.color)))
                .offset(y: short ? size * 0.02 : size * 0.01)
            VStack(spacing: size * 0.012) {
                if art.barcode && !short { Barcode(seed: art.arc).fill(ink).frame(width: size * 0.3, height: size * 0.06) }
                Text(art.code).font(.system(size: codeSize, weight: .bold, design: .monospaced)).foregroundStyle(ink)
                    .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: w * 0.5)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, bottomInset)
        }
        .frame(width: w, height: h)
    }
}

/// Text set along the top of a circle, letter by letter
struct CurvedText: View {
    let text: String
    let font: Font
    let radius: CGFloat
    var letterAngle: Double = 11

    var body: some View {
        let letters = Array(text)
        let start = -Double(letters.count - 1) / 2 * letterAngle
        ZStack {
            ForEach(letters.indices, id: \.self) { i in
                Text(String(letters[i])).font(font)
                    .offset(y: -radius)
                    .rotationEffect(.degrees(start + Double(i) * letterAngle))
            }
        }
    }
}

/// Thin and thick bars, the same for the same seed
struct Barcode: Shape {
    let seed: String
    func path(in r: CGRect) -> Path {
        var p = Path(), x = r.minX, i = 0
        let bytes = Array(seed.utf8)
        while x < r.maxX {
            let v = Int(bytes[i % bytes.count]) + i
            let bar = r.width * (v % 3 == 0 ? 0.05 : 0.025)
            p.addRect(CGRect(x: x, y: r.minY, width: min(bar, r.maxX - x), height: r.height))
            x += bar + r.width * (v % 2 == 0 ? 0.03 : 0.045)
            i += 1
        }
        return p
    }
}

/// The die-cut shapes
struct StickerOutline: InsettableShape {
    let shape: StickerArt.Shape
    var inset: CGFloat = 0

    func inset(by amount: CGFloat) -> StickerOutline { var s = self; s.inset += amount; return s }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        switch shape {
        case .round: return Circle().path(in: r)
        case .oval: return Ellipse().path(in: r)
        case .tall: return RoundedRectangle(cornerRadius: r.width * 0.5, style: .continuous).path(in: r)
        case .tag: return RoundedRectangle(cornerRadius: r.width * 0.22, style: .continuous).path(in: r)
        case .lemon:
            // An oval with a small point at each end, like a lemon
            var p = Path()
            let nub = r.width * 0.07
            let body = r.insetBy(dx: nub, dy: 0)
            p.move(to: CGPoint(x: r.minX, y: r.midY))
            p.addCurve(to: CGPoint(x: r.midX, y: r.minY), control1: CGPoint(x: body.minX, y: r.midY - r.height * 0.12), control2: CGPoint(x: body.minX + body.width * 0.12, y: r.minY))
            p.addCurve(to: CGPoint(x: r.maxX, y: r.midY), control1: CGPoint(x: body.maxX - body.width * 0.12, y: r.minY), control2: CGPoint(x: body.maxX, y: r.midY - r.height * 0.12))
            p.addCurve(to: CGPoint(x: r.midX, y: r.maxY), control1: CGPoint(x: body.maxX, y: r.midY + r.height * 0.12), control2: CGPoint(x: body.maxX - body.width * 0.12, y: r.maxY))
            p.addCurve(to: CGPoint(x: r.minX, y: r.midY), control1: CGPoint(x: body.minX + body.width * 0.12, y: r.maxY), control2: CGPoint(x: body.minX, y: r.midY + r.height * 0.12))
            p.closeSubpath()
            return p
        }
    }
}
