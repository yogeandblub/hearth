import SwiftUI

/// Monday to Sunday. The selected day is filled indigo, today is lilac, busy nights get a tangerine bolt.
struct WeekStrip: View {
    @Binding var selected: Int
    var today = 0
    var busy: Set<Int> = []
    private let days = ["M", "T", "W", "T", "F", "S", "S"]
    private let names = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { d in
                Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { selected = d } } label: {
                    VStack(spacing: Space.s) {
                        Text(days[d])
                            .font(.hearthHeadline)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(selected == d ? Color.hearthAction : (d == today ? Color.lilac : .clear)))
                            .foregroundStyle(selected == d ? Color.hearthOnAction : Color.hearthInk)
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Palette.tangerine)
                            .opacity(busy.contains(d) ? 1 : 0)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(names[d] + (busy.contains(d) ? ", busy night" : ""))
                .accessibilityAddTraits(selected == d ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// A grocery item. The check pops, and the row stays readable once it's in the basket.
struct GroceryRow: View {
    let name: String
    var detail: Chip? = nil
    @Binding var checked: Bool

    var body: some View {
        Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { checked.toggle() } } label: {
            HStack(spacing: Space.m) {
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(checked ? Palette.mint : Color.hearthInk)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: checked)
                Text(name)
                    .font(.hearthBody.weight(.semibold))
                    .strikethrough(checked, color: Color.hearthInk)
                    .foregroundStyle(Color.hearthInk)
                Spacer()
                if let detail { detail }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: checked)
        .accessibilityAddTraits(checked ? .isSelected : [])
    }
}

/// Chat bubbles: Grandma on blush (her tint) at the left, you on indigo at the right
struct ChatBubble: View {
    /// Grandma's face beside her bubbles; action cards indent to line up with the bubble
    static let avatar: CGFloat = 30
    let text: String
    var fromGrandma = true

    var body: some View {
        HStack(alignment: .bottom, spacing: Space.s) {
            if fromGrandma { GrandmaView(isIdle: false).frame(width: Self.avatar) } else { Spacer(minLength: 48) }
            Text(text)
                .font(.hearthBody)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 22, bottomLeadingRadius: fromGrandma ? 6 : 22,
                        bottomTrailingRadius: fromGrandma ? 22 : 6, topTrailingRadius: 22, style: .continuous)
                    .fill(fromGrandma ? Color.blush : Color.hearthAction))
                .foregroundStyle(fromGrandma ? Color.hearthInk : Color.hearthOnAction)
            if fromGrandma { Spacer(minLength: 48) }
        }
    }
}

/// Grandma's floating button. She sits above the tab bar; tapping her opens the chat.
struct GrandmaButton: View {
    var action: () -> Void
    @State private var hop = 0

    var body: some View {
        Button {
            hop += 1
            action()
        } label: {
            GrandmaView()
                .padding(10)
                .frame(width: 68, height: 68)
                .background(Circle().fill(Color.hearthCard).overlay(Circle().strokeBorder(Color.hearthLine)).softShadow(2))
        }
        .buttonStyle(.plain)
        .phaseAnimator([0, -14, 0], trigger: hop) { view, y in view.offset(y: y) } animation: { _ in .spring(response: 0.22, dampingFraction: 0.5) }
        .sensoryFeedback(.impact(weight: .medium), trigger: hop)
        .accessibilityLabel("Chat with Grandma")
    }
}
