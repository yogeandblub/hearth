import SwiftUI

/// Small facts about a meal or item. Each kind has its own colour, so meaning reads at a glance.
enum ChipKind {
    case time, useSoon, deal, atHome, busy, neutral

    var tint: Color {
        switch self {
        case .time, .neutral: .lilac
        case .useSoon, .busy: .tangerineTint
        case .deal: .sunTint
        case .atHome: .mintTint
        }
    }
    var defaultSymbol: String? {
        switch self {
        case .time: "clock.fill"
        case .useSoon: "hourglass"
        case .deal: "tag.fill"
        case .atHome: "checkmark.circle.fill"
        case .busy: "bolt.fill"
        case .neutral: nil
        }
    }
}

struct Chip: View {
    let text: String
    var kind: ChipKind = .neutral
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 5) {
            if let s = symbol ?? kind.defaultSymbol {
                Image(systemName: s).font(.caption2.weight(.bold))
            }
            Text(text).font(.hearthData).textCase(.uppercase)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(kind.tint))
        .foregroundStyle(Color.hearthInk)
    }
}

/// A row of chips that wraps onto a new line when it runs out of room
struct ChipRow: View {
    let chips: [Chip]
    var body: some View {
        FlowLayout(spacing: 6) { ForEach(chips.indices, id: \.self) { chips[$0] } }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, p) in arrange(width: bounds.width, subviews).points.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified)
        }
    }
    private func arrange(width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += row + spacing; row = 0 }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing; row = max(row, size.height); widest = max(widest, x - spacing)
        }
        return (points, CGSize(width: widest, height: y + row))
    }
}
