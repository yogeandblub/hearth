import SwiftUI

/*
 * Buttons, one job each:
 * - primary: the single main action on a screen. Indigo, softly lifted, with a faint top highlight so it
 *   reads as a pressable object. Pressing squashes it and drops the lift.
 * - secondary: the calm alternative ("Swap"). A white pill resting on the page.
 * - quiet: text only, for small or repeated actions.
 * - onColor: white with indigo text, for buttons on a photo or coloured background.
 */
enum HearthButtonKind { case primary, secondary, quiet, onColor }

struct HearthButtonStyle: ButtonStyle {
    var kind: HearthButtonKind = .primary
    var fullWidth = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.hearthHeadline)
            .padding(.horizontal, kind == .quiet ? 4 : 22)
            .padding(.vertical, kind == .quiet ? 6 : 15)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .foregroundStyle(foreground)
            .background {
                if kind != .quiet {
                    Capsule().fill(fill)
                        .overlay {
                            // Top highlight: light catching the upper edge
                            if kind == .primary {
                                Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.35), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
                            } else {
                                Capsule().strokeBorder(Color.hearthLine, lineWidth: 1)
                            }
                        }
                        .softShadow(pressed ? 0 : 0.6)
                }
            }
            .scaleEffect(pressed && kind != .quiet ? CGSize(width: 0.97, height: 0.94) : CGSize(width: 1, height: 1))
            .opacity(kind == .quiet && pressed ? 0.5 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.55), value: pressed)
            .sensoryFeedback(.impact(weight: .light), trigger: pressed) { _, now in now && kind == .primary }
    }

    private var fill: Color {
        switch kind { case .primary: .hearthAction; default: .hearthCard }
    }
    private var foreground: Color {
        switch kind { case .primary: .hearthOnAction; case .onColor: Palette.indigo; default: .hearthInk }
    }
}

extension ButtonStyle where Self == HearthButtonStyle {
    static var hearthPrimary: HearthButtonStyle { .init(kind: .primary) }
    static var hearthSecondary: HearthButtonStyle { .init(kind: .secondary) }
    static var hearthQuiet: HearthButtonStyle { .init(kind: .quiet) }
    static func hearth(_ kind: HearthButtonKind, fullWidth: Bool) -> HearthButtonStyle { .init(kind: kind, fullWidth: fullWidth) }
}

/// Round icon button for toolbars and cards
struct IconButton: View {
    let systemImage: String
    let label: String
    var action: () -> Void = {}
    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.hearthCard).overlay(Circle().strokeBorder(Color.hearthLine)).softShadow(0.5))
                .foregroundStyle(Color.hearthInk)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
