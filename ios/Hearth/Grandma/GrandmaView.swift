import SwiftUI

/// One piece of Grandma, drawn from GrandmaArt and scaled to fit the frame without stretching her
private struct GrandmaPart: Shape {
    let draw: (inout Path) -> Void
    func path(in rect: CGRect) -> Path {
        var p = Path()
        draw(&p)
        return p.applying(GrandmaPart.fit(rect))
    }
    static func fit(_ rect: CGRect) -> CGAffineTransform {
        let s = min(rect.width / GrandmaArt.size.width, rect.height / GrandmaArt.size.height)
        let dx = rect.midX - GrandmaArt.size.width * s / 2
        let dy = rect.midY - GrandmaArt.size.height * s / 2
        return CGAffineTransform(translationX: dx, y: dy).scaledBy(x: s, y: s)
    }
}

private struct GrandmaEye: Shape {
    let rect: CGRect
    func path(in frame: CGRect) -> Path { Path(ellipseIn: rect).applying(GrandmaPart.fit(frame)) }
}

/**
 * Grandma, the agent's face. Flat colour, no outlines, exactly as drawn.
 * She blinks every few seconds and bobs gently while `isIdle`; both stop when the user has
 * Reduce Motion on. Tapping is left to the parent (see GrandmaButton).
 */
struct GrandmaView: View {
    var isIdle = true
    @State private var blink = false
    @State private var bob = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            GrandmaPart(draw: GrandmaArt.brim).fill(Palette.indigo)
            GrandmaPart(draw: GrandmaArt.crown).fill(Palette.indigo)
            GrandmaPart(draw: GrandmaArt.face).fill(Palette.magenta)
            ForEach(GrandmaArt.eyes.indices, id: \.self) { i in
                GrandmaEye(rect: GrandmaArt.eyes[i])
                    .fill(.white)
                    // Blink by squashing each eye toward its own centre
                    .scaleEffect(x: 1, y: blink ? 0.1 : 1, anchor: UnitPoint(
                        x: GrandmaArt.eyes[i].midX / GrandmaArt.size.width,
                        y: GrandmaArt.eyes[i].midY / GrandmaArt.size.height))
            }
            GrandmaPart(draw: GrandmaArt.glasses).fill(Palette.indigo)
        }
        .aspectRatio(GrandmaArt.size, contentMode: .fit)
        .offset(y: bob ? -2 : 2)
        .accessibilityHidden(true)
        .task(id: isIdle && !reduceMotion) { await live() }
    }

    private func live() async {
        guard isIdle, !reduceMotion else { bob = false; return }
        withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { bob = true }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 2.5...5)))
            withAnimation(.easeIn(duration: 0.07)) { blink = true }
            try? await Task.sleep(for: .milliseconds(110))
            withAnimation(.easeOut(duration: 0.1)) { blink = false }
        }
    }
}

#Preview {
    GrandmaView().frame(width: 200).padding().background(Color.hearthBackground)
}
