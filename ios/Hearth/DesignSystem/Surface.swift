import SwiftUI

/*
 * Surfaces are soft and physical: white objects resting on the mist page, lit from above.
 * The shadow is two layers, a tight one that seats the object and a wide, faint one that lifts it.
 * Shadows are tinted indigo, not black, so they belong to the palette.
 */
struct SoftShadow: ViewModifier {
    var lift: CGFloat = 1 // 0 = resting, 1 = card, 2 = floating (Grandma's button, stickers)
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let ink = scheme == .dark ? Color.black : Palette.indigo
        content
            .shadow(color: ink.opacity(scheme == .dark ? 0.35 : 0.06), radius: 1 + lift, y: 1)
            .shadow(color: ink.opacity(scheme == .dark ? 0.45 : 0.09), radius: 8 + 10 * lift, y: 4 + 6 * lift)
    }
}

extension View {
    func softShadow(_ lift: CGFloat = 1) -> some View { modifier(SoftShadow(lift: lift)) }
}

/// A white card with a hairline inset border a few points in, like a card mounted in a frame.
/// Used for the cards that matter most (Tonight, your recipes); plain cards skip the inset.
struct InsetCard: ViewModifier {
    var inset: CGFloat = 5
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Color.hearthCard)
                    .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).stroke(Color.hearthLine, lineWidth: 1))
                    .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius - inset, style: .continuous)
                        .stroke(Color.hearthLine, lineWidth: 1).padding(inset))
            }
            .softShadow(1)
    }
}

extension View {
    func insetCard() -> some View { modifier(InsetCard()) }
}
