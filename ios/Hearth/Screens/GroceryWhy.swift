import SwiftUI

/**
 * Why something is on the grocery list, reached by swiping a row left: which planned meals need it
 * (day, meal and how much), whether it's on sale, and a way to ask Grandma for something to use instead.
 */
/// Opens `GroceryWhyScreen` for a grocery, by name (it's looked up fresh, so it's never stale)
struct GroceryRoute: Hashable { let name: String }

struct GroceryWhyScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let name: String

    /// The grocery as it is now; nil once it's ticked off, removed or substituted
    private var current: Planner.ListItem? { store.groceries?.all.first { $0.name == name } }

    /// A planned meal that uses this ingredient
    struct Use: Identifiable {
        var id: String { "\(week)-\(day)-\(slot.rawValue)" }
        let week: Week
        let day: Int
        let slot: Slot
        let recipe: Recipe
        let amount: String
    }

    var body: some View {
        Group {
            if let item = current { page(item) } else { gone }
        }
        .background(Color.hearthBackground)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Ticked off, removed, or swapped for something else while you were here
    private var gone: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text(name).font(.hearthHero).foregroundStyle(Color.hearthInk)
            Text(store.data.checked.contains(name) ? "It's in your basket." : "It's no longer on your list.")
                .font(.hearthBody).foregroundStyle(Color.hearthInk)
            Button("Back to the list") { dismiss() }.buttonStyle(.hearthSecondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Metrics.gutter).padding(.top, Space.s)
    }

    private func page(_ item: Planner.ListItem) -> some View {
        let uses = uses(item)
        return ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(item.name).font(.hearthHero).foregroundStyle(Color.hearthInk)
                    Text(summary(item, uses)).font(.hearthBody).foregroundStyle(Color.hearthInk)
                }

                if !uses.isEmpty {
                    VStack(alignment: .leading, spacing: Space.m) {
                        Text("Used in").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                        CardSurface {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(uses) { u in
                                    NavigationLink(value: RecipeRoute(recipeId: u.recipe.id, week: u.week, day: u.day, slot: u.slot)) {
                                        HStack(spacing: Space.m) {
                                            RecipeThumb(source: store.photo(for: u.recipe.id), placeholder: u.recipe.placeholder, size: 48)
                                            VStack(alignment: .leading, spacing: Space.xs) {
                                                Text(u.recipe.name).font(.hearthHeadline).multilineTextAlignment(.leading)
                                                Text("\(Days.label(u.week, u.day)) \(u.slot.rawValue.lowercased()) · \(u.amount)").font(.hearthCaption)
                                            }
                                            Spacer(minLength: 0)
                                            Image(systemName: "chevron.right").font(.caption.weight(.bold))
                                        }
                                        .foregroundStyle(Color.hearthInk)
                                        .padding(.vertical, Space.s)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    if u.id != uses.last?.id { Divider().overlay(Color.hearthLine) }
                                }
                            }
                        }
                    }
                }

                if let deal = item.deal, let key = item.dealKey {
                    VStack(alignment: .leading, spacing: Space.m) {
                        Text("On sale").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                        CouponTicket(dealKey: key, deal: deal, store: item.store ?? "the store")
                        Text("It clips itself when you tick \(item.name.lowercased()) off the list.")
                            .font(.hearthCaption).foregroundStyle(Color.hearthInk)
                    }
                }

                if !uses.isEmpty {
                    VStack(alignment: .leading, spacing: Space.m) {
                        Text("Rather not buy it?").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                        Text("Grandma can suggest something to use instead, maybe something already in your kitchen.")
                            .font(.hearthBody).foregroundStyle(Color.hearthInk)
                        Button("Ask Grandma for a substitute") { store.openChat(substitutePrompt(item, uses), from: "list:\(item.name)") }
                            .buttonStyle(HearthButtonStyle(kind: .primary, fullWidth: true))
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xxl)
        }
        // Nothing to scroll to below the last button: no bouncing into empty space
        .scrollBounceBehavior(.basedOnSize)
    }

    private func summary(_ item: Planner.ListItem, _ uses: [Use]) -> String {
        if uses.isEmpty { return "You added this yourself." }
        let n = uses.count
        let atHome = item.key.map { k in store.data.pantry.contains { $0.key == k } } ?? false
        return "Grandma put it on the list for \(n == 1 ? "one meal" : "\(n) meals") this \(uses.contains { $0.week == .next } ? "week and next" : "week")."
            + (atHome ? " You have some at home, but not enough for all of them." : " It isn't in your pantry.")
    }

    /// Every planned meal from today on (and next week once it's approved) that calls for this ingredient
    private func uses(_ item: Planner.ListItem) -> [Use] {
        guard let key = item.key else { return [] }
        let weeks: [Week] = store.data.nextApproved ? [.this, .next] : [.this]
        return weeks.flatMap { w in
            store.plan(w).enumerated().flatMap { d, meals -> [Use] in
                guard w == .next || d >= Days.today else { return [] }
                return meals.compactMap { m in
                    guard let r = Catalog.recipe(m.recipeId), let ing = r.ingredients.first(where: { $0.key == key }) else { return nil }
                    return Use(week: w, day: d, slot: m.slot, recipe: r, amount: ing.qty)
                }
            }
        }
    }

    private func substitutePrompt(_ item: Planner.ListItem, _ uses: [Use]) -> String {
        let meals = andList(Array(Set(uses.map { $0.recipe.name.lowercased() })).sorted())
        return "I'd rather not buy \(item.name.lowercased()). What could I use instead in \(meals)?"
    }
}
