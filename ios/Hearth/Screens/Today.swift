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
            .navigationDestination(for: CookRoute.self) { CookScreen(route: $0) }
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
            ScrollViewReader { proxy in
                ScrollView {
                    if let planner = store.planner {
                        content(planner)
                            .padding(.horizontal, Metrics.gutter)
                            .padding(.bottom, Space.xxl)
                    }
                }
                // During Grandma's tour there's room to scroll the lower parts up, clear of her card
                .contentMargins(.bottom, store.data.tourStep != nil ? 320 : 0, for: .scrollContent)
                // Grandma's tour: Tonight shows the page from the top, the rest scroll to the top edge
                .tourScroll { id in
                    if id == "today.tonight" || id == "grandma" { proxy.scrollTo("today.top", anchor: .top) }
                    else if id == "today.glance" { proxy.scrollTo(id, anchor: .top) }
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
                if let id = DebugLaunch.value("cook"), path.isEmpty { path.append(CookRoute(recipeId: id)) }
            }
        }
    }

    /// In order of importance, so the top of the screen answers "what's for dinner, can we afford it, what goes off":
    /// tonight's meal, then budget left and what's expiring side by side, then Grandma's asks, then the rest of the day.
    @ViewBuilder private func content(_ planner: Planner) -> some View {
        let today = store.plan(.this)[Days.today]
        let featured = today.first { $0.slot == .dinner } ?? today.last
        VStack(alignment: .leading, spacing: Space.l) {
            WeekStrip(selected: $selected, today: Days.today, busy: Set(planner.household.busy[.this] ?? []))
                .id("today.top")
            // The answers changed (a diet, an allergy, busy nights): the rest of this week waits for an OK.
            // First on the page: tonight may not fit the household any more
            if let proposal = store.data.proposedThisWeek {
                ApprovalCard(message: proposalText(proposal), approveLabel: "Use the new plan",
                             approve: { withAnimation(.snappy) { store.acceptProposedWeek(true); notice = "Done. The plan and list are updated." } },
                             dismiss: { withAnimation(.snappy) { store.acceptProposedWeek(false); notice = "Okay, the week stays as it was." } })
                .transition(.opacity)
            }


            if let featured, let r = Catalog.recipe(featured.recipeId) {
                let route = RecipeRoute(recipeId: r.id, week: .this, day: Days.today, slot: featured.slot)
                // The card opens the recipe; its button opens cooking. A tap gesture, not a link, so the button keeps its own tap.
                TonightCard(recipe: r, title: featured.slot == .dinner ? "Tonight" : "\(featured.slot.rawValue) today",
                            photo: store.photo(for: r.id),
                            start: { path.append(CookRoute(recipeId: r.id, week: .this, day: Days.today)) })
                    .contentShape(Rectangle())
                    .tourSpot("today.tonight")
                    .onTapGesture { path.append(route) }
                    .accessibilityAction(named: "Open recipe") { path.append(route) }
            } else {
                Text("Nothing planned today. Ask Grandma for an idea.").font(.hearthBody).foregroundStyle(Color.hearthInk)
            }

            // Information, not actions: flat on the page, full-width rows
            VStack(alignment: .leading, spacing: Space.l) {
                budgetRow(spent: store.spent, budget: Double(planner.profile.budget))
                Divider().overlay(Color.hearthLine)
                useSoonList
            }
            .padding(.horizontal, Space.xs)
            .tourSpot("today.glance")
            .id("today.glance")

            if !store.prepToday.isEmpty { prepList(store.prepToday) }

            ForEach(store.planApprovals) { a in
                ApprovalCard(message: a.text, approveLabel: a.action,
                             approve: { withAnimation(.snappy) { store.resolve(a, accepted: true); notice = "Done. The plan and list are updated." } },
                             dismiss: { withAnimation(.snappy) { store.resolve(a, accepted: false); notice = "Okay, nothing changed." } })
                .transition(.asymmetric(insertion: .opacity, removal: .scale(scale: 0.9).combined(with: .opacity)))
            }
            if let notice, store.planApprovals.isEmpty, store.data.proposedThisWeek == nil {
                Label(notice, systemImage: "checkmark.circle.fill").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                    .padding(.horizontal, Space.l).padding(.vertical, Space.m)
                    .background(Capsule().fill(Color.mintTint))
                    .sensoryFeedback(.success, trigger: notice)
                    .task(id: notice) { // gone after 3 seconds
                        try? await Task.sleep(for: .seconds(3))
                        withAnimation(.easeOut) { self.notice = nil }
                    }
            }

            dayMeals(planner, excluding: selected == Days.today ? featured : nil)
        }
    }

    /**
     * Make-ahead reminders, flat like the rest of the day's information: "Tonight" for what needs a night
     * in the fridge or a busy tomorrow, "This weekend" for next week's snacks and batch dinners. Each opens
     * its recipe.
     */
    private func prepList(_ tasks: [AppStore.PrepTask]) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Divider().overlay(Color.hearthLine).padding(.bottom, Space.xs)
            ForEach([true, false], id: \.self) { tonight in
                let group = tasks.filter { $0.tonight == tonight }
                if !group.isEmpty {
                    Text(tonight ? "Prep tonight" : "Prep this weekend").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(group) { t in
                        Button { path.append(RecipeRoute(recipeId: t.recipeId, week: t.week, day: t.day, slot: t.slot)) } label: {
                            HStack(alignment: .top, spacing: Space.m) {
                                Image(systemName: "timer").font(.system(size: 18, weight: .semibold)).frame(width: 24)
                                VStack(alignment: .leading, spacing: Space.xs) {
                                    Text(t.label).font(.hearthBody.weight(.semibold))
                                    Text(t.task).font(.hearthCaption).fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                                Chip(text: "\(t.minutes) min", kind: .time)
                            }
                            .foregroundStyle(Color.hearthInk)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, Space.xs)
    }

    /// "$26 left of $90 this week", with the bar running the full width underneath
    /// "Your answers changed, so I redrafted the rest of this week: 4 meals change. Tonight: …"
    private func proposalText(_ proposal: WeekPlan) -> String {
        let current = store.plan(.this)
        var changed = 0
        for d in Days.today..<7 {
            for slot in Slot.allCases {
                let was: String? = current[d].first { $0.slot == slot }?.recipeId
                let now: String? = proposal[d].first { $0.slot == slot }?.recipeId
                if was != now { changed += 1 }
            }
        }
        let tonight = proposal[Days.today].first { $0.slot == .dinner }.flatMap { Catalog.recipe($0.recipeId)?.name }
        let n = max(changed, 1)
        return "Your answers changed, so I redrafted the rest of this week to fit: \(n == 1 ? "1 meal changes" : "\(n) meals change")"
            + (tonight.map { ", including tonight: \($0.lowercased())." } ?? ".") + " Use the new plan?"
    }

    private func budgetRow(spent: Double, budget: Double) -> some View {
        let over = spent > budget
        return VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text("Budget").font(.hearthHeadline)
                Spacer()
                Text(money(abs(budget - spent))).font(.hearthNumber).foregroundStyle(over ? Color.hearthBusy : Color.hearthInk)
                Text(over ? "over \(money(budget))" : "left of \(money(budget))").font(.hearthCaption)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.lilac)
                    Capsule().fill(over ? Palette.tangerine : Palette.mint)
                        .frame(width: g.size.width * min(1, max(0, (budget - spent) / max(budget, 1))))
                }
            }
            .frame(height: 8)
        }
        .foregroundStyle(Color.hearthInk)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(over ? "\(money(spent - budget)) over budget this week" : "\(money(budget - spent)) of \(money(budget)) budget left this week")
    }

    /// What's about to go off, soonest first: one row each, days left in the warning colour
    private var useSoonList: some View {
        let items = store.useSoon
        return VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("Use soon").font(.hearthHeadline)
                Spacer()
                if items.isEmpty { Text(store.data.pantry.isEmpty ? "Add what's at home in Pantry" : "Your pantry is fresh").font(.hearthCaption) }
            }
            ForEach(Array(items.prefix(4).enumerated()), id: \.element.id) { i, item in
                if i > 0 { Divider().overlay(Color.hearthLine) }
                HStack(alignment: .firstTextBaseline) {
                    Text(item.name).font(.hearthBody)
                    Spacer()
                    Text(expiryText(item.daysLeft ?? 0)).font(.hearthData).foregroundStyle(Color.hearthBusy)
                }
            }
            if items.count > 4 {
                Text("and \(items.count - 4) more in your pantry").font(.hearthCaption)
            }
        }
        .foregroundStyle(Color.hearthInk)
    }


    /// The rest of the day. Meals whose time has passed fade, so what's still to come stands out.
    @ViewBuilder private func dayMeals(_ planner: Planner, excluding: PlannedMeal?) -> some View {
        let meals = store.plan(.this)[selected].filter { $0 != excluding }
        if !meals.isEmpty || selected != Days.today {
            SectionTitle(text: selected == Days.today ? "Also today" : Days.names[selected])
            Group {
                VStack(alignment: .leading, spacing: Space.l) {
                    if meals.isEmpty { Text("Nothing planned.").font(.hearthBody).foregroundStyle(Color.hearthInk) }
                    ForEach(Array(meals.enumerated()), id: \.offset) { i, m in
                        if let r = Catalog.recipe(m.recipeId) {
                            let past = selected == Days.today && m.slot.isPast()
                            if i > 0 { Divider().overlay(Color.hearthLine) }
                            NavigationLink(value: RecipeRoute(recipeId: r.id, week: .this, day: selected, slot: m.slot)) {
                                MealRow(recipe: r, slot: m.slot, photo: store.photo(for: r.id), chips: past ? [] : [coverageChip(planner.coverage(r))])
                                    .opacity(past ? 0.45 : 1)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(past ? "Earlier today" : "")
                        }
                    }
                }
            }
        }
    }
}

extension Slot {
    /// Whether this meal's time has gone by today: breakfast after 11, lunch after 3, dinner after 9
    func isPast(_ now: Date = .now) -> Bool {
        let hour = Calendar.current.component(.hour, from: now)
        switch self { case .breakfast: return hour >= 11; case .lunch: return hour >= 15; case .snack: return hour >= 18; case .dinner: return hour >= 21 }
    }
}

func expiryText(_ days: Int) -> String {
    days <= 0 ? "Use today" : days == 1 ? "1 day left" : "\(days) days left"
}

func coverageChip(_ c: Planner.Coverage) -> Chip {
    c.missing.isEmpty ? Chip(text: "All at home", kind: .atHome) : Chip(text: "\(c.missing.count) to buy", kind: .deal, symbol: "cart.fill")
}
