import SwiftUI

#if DEBUG

/// Every component and colour on one scrolling page, for design review. Debug builds only: never ships.
/// Sample web photos: one that loads (Wikimedia Commons, "Pasta Puttanesca") and one that fails, to show the fallback
enum KitSamples {
    static let pasta = URL(string: "https://upload.wikimedia.org/wikipedia/commons/thumb/a/ac/Pasta_Puttanesca.jpg/960px-Pasta_Puttanesca.jpg")!
    static let broken = URL(string: "https://upload.wikimedia.org/wikipedia/commons/no-such-photo.jpg")!
}

struct KitScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var day = 2
    @State private var lemons = false
    @State private var basil = true

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    section("Grandma") {
                        HStack(alignment: .bottom, spacing: 24) {
                            GrandmaView().frame(width: 120)
                            GrandmaView().frame(width: 64)
                            GrandmaButton {}
                        }
                    }
                    section("Stickers") {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Space.l)], spacing: Space.xl) {
                            ForEach(Achievements.all.dropFirst(Int(DebugLaunch.value("kitSkip") ?? "") ?? 0)) { a in AchievementSticker(art: a.art, size: 150) }
                        }
                        KitchenProfile(stickers: Array(Achievements.all.prefix(5)), earnedCount: 5).frame(maxWidth: .infinity)
                    }
                    section("Colour") {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                            swatch("Indigo", Palette.indigo, "#2E3192", light: false)
                            swatch("Indigo deep", Palette.indigoDeep, "#1B1D5E", light: false)
                            swatch("Magenta", Palette.magenta, "Grandma only", light: false)
                            swatch("Sun", Palette.sun, "#FFC83D")
                            swatch("Mint", Palette.mint, "#1FB386")
                            swatch("Tangerine", Palette.tangerine, "#FF7A45")
                            swatch("Mist", Palette.mist, "#F2F4F9")
                            swatch("Blush", .blush, "tint")
                            swatch("Lilac", .lilac, "tint")
                        }
                    }
                    section("Type") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Pasta puttanesca").font(.hearthHero)
                            Text("This week").font(.hearthTitle)
                            Text("Lemony garlic pasta").font(.hearthHeadline)
                            Text("Bring a big pot of salted water to the boil.").font(.hearthBody)
                            Text("20 MIN  ·  2 DAYS LEFT  ·  $0.50 OFF").font(.hearthData)
                            Text("$82.40").font(.hearthNumber)
                        }
                        .foregroundStyle(Color.hearthInk)
                    }
                    section("Buttons") {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 12) {
                                Button("Approve week") {}.buttonStyle(.hearthPrimary)
                                Button("Swap") {}.buttonStyle(.hearthSecondary)
                                Button("Not now") {}.buttonStyle(.hearthQuiet)
                            }
                            Button("Add 4 items to the list") {}.buttonStyle(.hearth(.primary, fullWidth: true))
                            HStack { IconButton(systemImage: "arrow.up.arrow.down", label: "Swap"); IconButton(systemImage: "square.and.arrow.up", label: "Share") }
                        }
                    }
                    section("Chips") {
                        ChipRow(chips: [
                            Chip(text: "20 min", kind: .time), Chip(text: "Use soon", kind: .useSoon),
                            Chip(text: "$1 off", kind: .deal), Chip(text: "At home", kind: .atHome),
                            Chip(text: "Busy night", kind: .busy), Chip(text: "Vegetarian", kind: .neutral, symbol: "leaf.fill"),
                        ])
                    }
                    section("Week") { WeekStrip(selected: $day, today: 0, busy: [1, 3]) }
                    if let pasta = Catalog.recipe("lemony-pasta"), let planner = store.planner {
                        section("Tonight") { TonightCard(recipe: pasta, title: "Tonight", photo: .web(KitSamples.pasta)) }
                    }
                    section("Photos") {
                        HStack(spacing: 10) {
                            photoState("Web", .web(KitSamples.pasta))
                            photoState("No photo", .none)
                            photoState("Failed", .web(KitSamples.broken))
                        }
                    }
                    section("Needs your OK") { ApprovalCard(message: "Next week is ready: 14 meals, about $96 of groceries. Approve it?", approveLabel: "Approve") }
                    section("Meals") {
                        CardSurface {
                            VStack(alignment: .leading, spacing: 16) {
                                ForEach(Catalog.recipes.prefix(4), id: \.id) { r in MealRow(recipe: r, slot: .dinner) }
                            }
                        }
                    }
                    section("Coupons") {
                        HStack(spacing: Space.m) {
                            ForEach(["salmon", "berries", "limes", "tomatoes", "yogurt", "honey", "bread"], id: \.self) { k in
                                ProductIcon(kind: CouponLook.of(k).icon).frame(width: 40, height: 40)
                            }
                        }
                        CouponTicket(dealKey: "salmon", deal: "$4.00 off", store: "Market Basket")
                        CouponTicket(dealKey: "chickpeas", deal: "Buy one get one", store: "Market Basket")
                        CouponTicket(dealKey: "limes", deal: "5 for $2", store: "Stop & Shop")
                    }
                    section("Budget") { BudgetMeter(spent: 82, budget: 120) }
                    section("List") {
                        CardSurface {
                            VStack(spacing: 14) {
                                GroceryRow(name: "Lemons", detail: Chip(text: "$0.50 off", kind: .deal), checked: $lemons)
                                GroceryRow(name: "Basil", checked: $basil)
                            }
                        }
                    }
                    section("Chat") {
                        VStack(spacing: 10) {
                            ChatBubble(text: "What are we feeling tonight, dear?")
                            ChatBubble(text: "Something quick, no meat", fromGrandma: false)
                        }
                    }
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 120)
            }
            .onAppear {
                // Debug builds: launch with `-kit "Your recipe"` to open scrolled to that section (for screenshots)
                #if DEBUG
                if let target = UserDefaults.standard.string(forKey: "kit") { proxy.scrollTo(target, anchor: .top) }
                #endif
            }
            }
            .background(Color.hearthBackground)
            .navigationTitle("Kit")
            .toolbar { Button("Done") { dismiss() }.tint(Color.hearthInk) }
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.hearthTitle).foregroundStyle(Color.hearthInk)
            content()
        }
        .id(title)
    }

    private func photoState(_ label: String, _ source: PhotoSource) -> some View {
        VStack(spacing: 8) {
            FoodArt(source: source, color: .sunTint, symbol: "fork.knife", size: 84)
            Text(label).font(.hearthCaption).foregroundStyle(Color.hearthInk)
        }
        .frame(maxWidth: .infinity)
    }

    private func swatch(_ name: String, _ color: Color, _ hex: String, light: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Spacer()
            Text(name).font(.hearthHeadline)
            Text(hex).font(.hearthCaption)
        }
        .foregroundStyle(light ? Palette.indigo : .white)
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).fill(color))
        .overlay(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).stroke(Color.hearthLine))
    }
}
#endif
