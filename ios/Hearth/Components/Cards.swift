import SwiftUI

/// Grandma's face outline, stretched to any frame. Small food thumbnails sit in her shape, so the
/// brand shows up without putting her face everywhere. Big photos use plain rounded corners.
struct Cloud: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        GrandmaArt.face(&p)
        let b = p.boundingRect
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: rect.width / b.width, y: rect.height / b.height)
            .translatedBy(x: -b.minX, y: -b.minY))
    }
}

extension Recipe {
    /// The illustration shown until the recipe has a photo: its own colour (from the recipe data) and a symbol for the dish
    var placeholder: RecipePlaceholder {
        let symbol = tags.contains("breakfast") ? "cup.and.saucer.fill"
            : tags.contains("snack") ? "carrot.fill"
            : tags.contains("soup") ? "mug.fill"
            : tags.contains("salmon") ? "fish.fill"
            : tags.contains("eggs") ? "frying.pan.fill"
            : tags.contains("curry") ? "flame.fill"
            : tags.contains("lunch") ? "takeoutbag.and.cup.and.straw.fill"
            : tags.contains("mexican") ? "leaf.fill"
            : "fork.knife"
        return RecipePlaceholder(color: Color(hex: tint), symbol: symbol)
    }
}

/// A card: white, softly lifted. Only for things you act on (a button, a swap, an approval);
/// information sits flat on the page. Tints are for warnings and success only.
struct CardSurface<Content: View>: View {
    var fill: Color = .hearthCard
    var padding: CGFloat = Metrics.cardPadding
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(fill))
            .softShadow(fill == .hearthCard ? 0.7 : 0)
    }
}

/// The top of Today: the next meal, compact. When and how long on top, the dish beside a small photo, one button.
struct TonightCard: View {
    let recipe: Recipe
    let title: String // "Tonight", "Lunch today"
    var photo: PhotoSource = .none
    var start: () -> Void = {}

    var body: some View {
        VStack(spacing: Space.l) {
            // Two columns: when, how long and the dish on the left; the photo fills the right at the same height
            HStack(alignment: .top, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.m) {
                    HStack(spacing: Space.s) {
                        label(title, symbol: "moon.stars.fill")
                        label("\(recipe.minutes) min", symbol: "clock.fill")
                    }
                    Text(recipe.name)
                        .font(.hearthTitle)
                        .foregroundStyle(Color.hearthInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("Start cooking", action: start).buttonStyle(.hearthPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                RecipePhoto(source: photo, placeholder: recipe.placeholder)
                    .frame(width: 132)
                    .frame(minHeight: 150, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius, style: .continuous))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Metrics.cardPadding)
        .insetCard()
    }
}

extension TonightCard {
    /// Same look and font as every chip
    fileprivate func label(_ text: String, symbol: String) -> some View {
        HStack(spacing: Space.xs) {
            Image(systemName: symbol).font(.caption2.weight(.bold))
            Text(text).font(.hearthData)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(Color.lilac))
        .foregroundStyle(Color.hearthInk)
    }
}

/// One meal in a list or the week view
struct MealRow: View {
    let recipe: Recipe
    var slot: Slot? = nil
    var photo: PhotoSource = .none
    var chips: [Chip] = []

    var body: some View {
        HStack(spacing: Space.m) {
            RecipeThumb(source: photo, placeholder: recipe.placeholder)
            VStack(alignment: .leading, spacing: Space.s) {
                Text(recipe.name).font(.hearthHeadline).foregroundStyle(Color.hearthInk).multilineTextAlignment(.leading)
                ChipRow(chips: (slot.map { [Chip(text: $0.rawValue, kind: .neutral, symbol: $0.symbol)] } ?? [])
                    + [Chip(text: "\(recipe.minutes) min", kind: .time)] + chips)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

/// Grandma asking for an OK before she changes the plan or spends money
struct ApprovalCard: View {
    let message: String
    var approveLabel = "Sounds good"
    var approve: () -> Void = {}
    var dismiss: () -> Void = {}

    var body: some View {
        CardSurface {
            HStack(alignment: .top, spacing: Space.m) {
                GrandmaView(isIdle: false).frame(width: 40)
                VStack(alignment: .leading, spacing: Space.l) {
                    Text(message).font(.hearthBody.weight(.medium)).foregroundStyle(Color.hearthInk)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: Space.m) {
                        Button(approveLabel, action: approve).buttonStyle(.hearthPrimary)
                        Button("Not now", action: dismiss).buttonStyle(.hearthQuiet)
                    }
                }
            }
        }
    }
}

/// Weekly grocery budget: how much is spent and planned against the limit
struct BudgetMeter: View {
    let spent: Double
    let budget: Double

    var body: some View {
        Group {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack(alignment: .firstTextBaseline) {
                    Text(money(spent)).font(.hearthNumber).foregroundStyle(Color.hearthInk)
                    Text("of \(money(budget)) this week").font(.hearthBody).foregroundStyle(Color.hearthInk)
                    Spacer()
                    Chip(text: budget >= spent ? "\(money(budget - spent)) left" : "\(money(spent - budget)) over", kind: budget >= spent ? .deal : .useSoon, symbol: "leaf.fill")
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.lilac)
                        Capsule().fill(budget >= spent ? Palette.sun : Palette.tangerine).frame(width: g.size.width * min(1, spent / max(budget, 1)))
                    }
                }
                .frame(height: 14)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Spent \(Int(spent)) of \(Int(budget)) dollars this week")
    }
}

/// A row of numbers with labels, for "at a glance" summaries
struct StatRow: View {
    let stats: [(value: String, label: String)]
    var body: some View {
        HStack(spacing: Space.m) {
            ForEach(stats.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(stats[i].value).font(.hearthNumber).foregroundStyle(Color.hearthInk).contentTransition(.numericText())
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(stats[i].label.uppercased()).font(.hearthData).foregroundStyle(Color.hearthInk)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, Space.s)
        .accessibilityElement(children: .combine)
    }
}

/// A screen section heading
struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text).font(.hearthTitle).foregroundStyle(Color.hearthInk).padding(.top, Space.s)
    }
}
