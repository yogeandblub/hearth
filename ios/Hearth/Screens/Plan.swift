import SwiftUI

/// This week and next. Swap or add any meal from Grandma's ranked alternatives; approve next week.
struct PlanScreen: View {
    @Environment(AppStore.self) private var store
    @State private var week: Week = .this
    @State private var swapping: SwapTarget?

    struct SwapTarget: Identifiable { let week: Week; let day: Int; let slot: Slot; var id: String { "\(week)\(day)\(slot)" } }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    if let planner = store.planner {
                        content(planner).padding(.horizontal, Metrics.gutter).padding(.bottom, 120)
                    }
                }
                // This week opens at today, not at days that have already gone by
                .onAppear { if Days.today > 0 { proxy.scrollTo(Days.today, anchor: .top) } }
                .onChange(of: week) { proxy.scrollTo(week == .this ? Days.today : 0, anchor: .top) }
            }
            .background(Color.hearthBackground)
            .navigationTitle("Plan")
            .sheet(item: $swapping) { t in SwapSheet(target: t).presentationDetents([.medium, .large]) }
            .recipeDestinations()
        }
    }

    @ViewBuilder private func content(_ planner: Planner) -> some View {
        let days = store.plan(week)
        let g = planner.weekGroceries(days, fromDay: week == .this ? Days.today : 0)
        let slots = Slot.allCases.filter { s in planner.profile.meals.contains(s) || days.contains { $0.contains { $0.slot == s } } }
        VStack(alignment: .leading, spacing: 16) {
            Picker("Week", selection: $week.animation(.snappy)) {
                Text("This week").tag(Week.this)
                Text(store.data.nextApproved ? "Next week" : "Next week (draft)").tag(Week.next)
            }
            .pickerStyle(.segmented)

            if week == .next {
                if store.data.nextApproved {
                    Label("Next week is approved. Your list and coupons are ready.", systemImage: "checkmark.circle.fill")
                        .font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Color.mintTint))
                } else {
                    ApprovalCard(message: "I drafted next week from your answers, your busy nights, what's in the pantry and this week's deals. Swap anything you like, then approve it.",
                                 approveLabel: "Approve week",
                                 approve: { withAnimation(.snappy) { store.approveNext() } },
                                 dismiss: { store.openChat("For next week, ") })
                }
            }

            StatRow(stats: [
                ("\(days.filter { $0.contains { $0.slot == .dinner } }.count)", "dinners"),
                ("\(g.items.count)", "to buy"),
                (money(g.cost), "groceries"),
                (money(g.saved), "saved"),
            ])

            ForEach(0..<7, id: \.self) { d in
                dayCard(planner, day: d, meals: days[d], slots: slots).id(d)
            }
        }
    }

    private func dayCard(_ planner: Planner, day d: Int, meals: [PlannedMeal], slots: [Slot]) -> some View {
        let editable = Days.isEditable(week, d)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(week == .this && d == Days.today ? "Today" : Days.names[d]).font(.hearthTitle)
                Text(Days.monthDay(Days.date(week, d)).uppercased()).font(.hearthData)
                Spacer()
                if planner.household.busy[week, default: []].contains(d) { Chip(text: "Busy night", kind: .busy) }
            }
            .foregroundStyle(Color.hearthInk)
            CardSurface(padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(slots.enumerated()), id: \.element) { i, slot in
                        if i > 0 { Divider().overlay(Color.hearthLine) }
                        HStack(spacing: 10) {
                            if let m = meals.first(where: { $0.slot == slot }), let r = Catalog.recipe(m.recipeId) {
                                NavigationLink(value: RecipeRoute(recipeId: r.id, week: week, day: d, slot: slot)) {
                                    MealRow(recipe: r, slot: slot, photo: store.photo(for: r.id), chips: [coverageChip(planner.coverage(r))])
                                }
                                .buttonStyle(.plain)
                                if editable {
                                    IconButton(systemImage: "arrow.triangle.2.circlepath", label: "Swap \(slot.rawValue.lowercased())") {
                                        swapping = SwapTarget(week: week, day: d, slot: slot)
                                    }
                                }
                            } else {
                                Label("No \(slot.rawValue.lowercased()) planned", systemImage: slot.symbol)
                                    .font(.hearthBody).foregroundStyle(Color.hearthInk)
                                Spacer()
                                if editable {
                                    Button("Add") { swapping = SwapTarget(week: week, day: d, slot: slot) }.buttonStyle(.hearthSecondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .opacity(editable ? 1 : 0.55)
    }
}

/// Grandma's best options for one meal, each with the reason she'd pick it
struct SwapSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let target: PlanScreen.SwapTarget

    var body: some View {
        let meals = store.plan(target.week)[target.day]
        let current = meals.first { $0.slot == target.slot }.flatMap { Catalog.recipe($0.recipeId) }
        let alts = store.planner?.alternatives(target.week, target.day, target.slot, meals: meals) ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(current.map { "Instead of \($0.name.lowercased())" } ?? "\(target.slot.rawValue) for \(Days.label(target.week, target.day).lowercased())")
                    .font(.hearthTitle).foregroundStyle(Color.hearthInk)
                if alts.isEmpty {
                    Text("Nothing else fits this slot right now.").font(.hearthBody).foregroundStyle(Color.hearthInk)
                }
                ForEach(alts, id: \.recipe.id) { a in
                    CardSurface(padding: 16) {
                        VStack(alignment: .leading, spacing: 12) {
                            MealRow(recipe: a.recipe, photo: store.photo(for: a.recipe.id))
                            if let why = a.reasons.first {
                                Label(why.text, systemImage: why.kind.symbol).font(.hearthBody).foregroundStyle(Color.hearthInk)
                            }
                            Button("Choose") {
                                store.setMeal(target.week, target.day, target.slot, a.recipe.id)
                                dismiss()
                            }
                            .buttonStyle(.hearth(.primary, fullWidth: true))
                        }
                    }
                }
            }
            .padding(Metrics.gutter)
        }
        .background(Color.hearthBackground)
        .sensoryFeedback(.success, trigger: store.plan(target.week)[target.day])
    }
}
