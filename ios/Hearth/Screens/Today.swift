import SwiftUI

/// Where a recipe link goes: which recipe, and which planned meal it is (for "why it was picked")
struct RecipeRoute: Hashable {
    let recipeId: String
    var week: Week = .this
    var day: Int = Days.today
    var slot: Slot? = nil
}

extension View {
    /// Every tab can open a recipe
    func recipeDestinations() -> some View {
        navigationDestination(for: RecipeRoute.self) { RecipeScreen(route: $0) }
    }
}

/// Home: the day at a glance. Tonight's meal, Grandma's suggestions, the week, budget and what to use soon.
struct TodayScreen: View {
    @Environment(AppStore.self) private var store
    @State private var path = NavigationPath()
    @State private var selected = Days.today
    @State private var notice: String?
    @State private var kitchenOpen = DebugLaunch.flag("kitchen")

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                if let planner = store.planner {
                    content(planner)
                        .padding(.horizontal, Metrics.gutter)
                        .padding(.bottom, Space.xxl)
                }
            }
            .background(Color.hearthBackground)
            .navigationTitle("Today")
            .toolbar {
                Button { kitchenOpen = true } label: {
                    Image(systemName: "person.2.fill").font(.system(size: 14, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.lilac))
                        .foregroundStyle(Color.hearthInk)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Your kitchen")
            }
            .sheet(isPresented: $kitchenOpen) { HouseholdScreen() }
            .recipeDestinations()
            .onAppear {
                // Debug builds: `-recipe lemony-pasta` opens a recipe (for screenshots)
                if let id = DebugLaunch.value("recipe"), path.isEmpty { path.append(RecipeRoute(recipeId: id)) }
            }
        }
    }

    @ViewBuilder private func content(_ planner: Planner) -> some View {
        let today = store.plan(.this)[Days.today]
        let featured = today.first { $0.slot == .dinner } ?? today.last
        VStack(alignment: .leading, spacing: Space.l) {
            WeekStrip(selected: $selected, today: Days.today, busy: Set(planner.household.busy[.this] ?? []))

            if let featured, let r = Catalog.recipe(featured.recipeId) {
                let route = RecipeRoute(recipeId: r.id, week: .this, day: Days.today, slot: featured.slot)
                NavigationLink(value: route) {
                    TonightCard(recipe: r, title: featured.slot == .dinner ? "Tonight" : "\(featured.slot.rawValue) today",
                                coverage: planner.coverage(r),
                                useSoon: r.ingredients.filter { store.pantryByKey[$0.key]?.useSoon == true }.count,
                                photo: store.photo(for: r.id),
                                start: { path.append(route) })
                }
                .buttonStyle(.plain)
            } else {
                CardSurface { Text("Nothing planned today. Ask Grandma for an idea.").font(.hearthBody).foregroundStyle(Color.hearthInk) }
            }

            ForEach(store.approvals) { a in
                ApprovalCard(message: a.text, approveLabel: a.action,
                             approve: { withAnimation(.snappy) { store.resolve(a, accepted: true); notice = "Done. The plan and list are updated." } },
                             dismiss: { withAnimation(.snappy) { store.resolve(a, accepted: false); notice = "Okay, nothing changed." } })
                .transition(.asymmetric(insertion: .opacity, removal: .scale(scale: 0.9).combined(with: .opacity)))
            }
            if let notice, store.approvals.isEmpty {
                Label(notice, systemImage: "checkmark.circle.fill").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                    .padding(.horizontal, Space.l).padding(.vertical, Space.m)
                    .background(Capsule().fill(Color.mintTint))
                    .sensoryFeedback(.success, trigger: notice)
            }

            dayMeals(planner, excluding: selected == Days.today ? featured : nil)

            BudgetMeter(spent: Catalog.weekSpent, budget: Double(planner.profile.budget))

            if !store.useSoon.isEmpty {
                SectionTitle(text: "Use soon")
                CardSurface {
                    VStack(spacing: Space.l) {
                        ForEach(store.useSoon) { item in
                            HStack {
                                Text(item.name).font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                                Spacer()
                                if let uses = Catalog.recipes.first(where: { $0.ingredients.contains { $0.key == item.key } }) {
                                    NavigationLink(value: RecipeRoute(recipeId: uses.id)) {
                                        Text("Cook it").font(.hearthData).foregroundStyle(Color.hearthInk).underline()
                                    }
                                }
                                Chip(text: expiryText(item.daysLeft ?? 0), kind: .useSoon)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func dayMeals(_ planner: Planner, excluding: PlannedMeal?) -> some View {
        let meals = store.plan(.this)[selected].filter { $0 != excluding }
        if !meals.isEmpty || selected != Days.today {
            SectionTitle(text: selected == Days.today ? "Also today" : Days.names[selected])
            CardSurface {
                VStack(alignment: .leading, spacing: Space.l) {
                    if meals.isEmpty { Text("Nothing planned.").font(.hearthBody).foregroundStyle(Color.hearthInk) }
                    ForEach(Array(meals.enumerated()), id: \.offset) { i, m in
                        if let r = Catalog.recipe(m.recipeId) {
                            if i > 0 { Divider().overlay(Color.hearthLine) }
                            NavigationLink(value: RecipeRoute(recipeId: r.id, week: .this, day: selected, slot: m.slot)) {
                                MealRow(recipe: r, slot: m.slot, photo: store.photo(for: r.id), chips: [coverageChip(planner.coverage(r))])
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}

func expiryText(_ days: Int) -> String {
    days <= 0 ? "Use today" : days == 1 ? "1 day left" : "\(days) days left"
}

func coverageChip(_ c: Planner.Coverage) -> Chip {
    c.missing.isEmpty ? Chip(text: "All at home", kind: .atHome) : Chip(text: "\(c.missing.count) to buy", kind: .deal, symbol: "cart.fill")
}
