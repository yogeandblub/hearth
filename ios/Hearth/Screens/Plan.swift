import SwiftUI

/**
 * Plan as a calendar: month and week strip pinned at the top, and an agenda of days underneath.
 * Each day is one card: the date on the left, then its meals and any busy time from the calendar.
 * Days already gone by are left out, so the agenda always starts at today, at the top of the page.
 */
struct PlanScreen: View {
    @Environment(AppStore.self) private var store
    @State private var stripWeek: Week = DebugLaunch.value("week") == "next" ? .next : .this // `-week next` for screenshots
    @State private var selected = DayRef(week: .this, day: Days.today)
    @State private var swapping: SwapTarget?
    @State private var calendarOpen = DebugLaunch.flag("calendar")

    struct SwapTarget: Identifiable { let week: Week; let day: Int; let slot: Slot; var id: String { "\(week)\(day)\(slot)" } }
    struct DayRef: Hashable { let week: Week; let day: Int }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                if let planner = store.planner {
                    ScrollViewReader { proxy in
                        ScrollView {
                            agenda(planner).padding(.horizontal, Metrics.gutter).padding(.top, Space.s).padding(.bottom, Space.xxl)
                        }
                        .scrollIndicators(.hidden)
                        .onChange(of: selected) { _, day in
                            withAnimation(.snappy) { proxy.scrollTo(day, anchor: .top) }
                        }
                    }
                }
            }
            .background(Color.hearthBackground)
            .toolbar(.hidden, for: .navigationBar)
            .task { await store.refreshCalendar() }
            .sheet(item: $swapping) { t in SwapSheet(target: t).presentationDetents([.medium, .large]) }
            .sheet(isPresented: $calendarOpen) {
                ScrollView { CalendarCard().padding(Metrics.gutter) }
                    .background(Color.hearthBackground)
                    .presentationDetents([.height(320), .medium])
            }
            .recipeDestinations()
        }
    }

    // MARK: Header and week strip

    private var header: some View {
        VStack(spacing: Space.l) {
            HStack(spacing: Space.m) {
                Menu {
                    Button("This week") { jump(.this) }
                    Button(store.data.nextApproved ? "Next week" : "Next week (draft)") { jump(.next) }
                } label: {
                    HStack(spacing: Space.s) {
                        Text(Days.date(stripWeek, 0).formatted(.dateTime.month(.wide).year()))
                            .font(.system(.title, weight: .bold))
                            .contentTransition(.numericText())
                        Image(systemName: "chevron.down").font(.system(size: 15, weight: .bold))
                    }
                    .foregroundStyle(Color.hearthInk)
                }
                Spacer()
                IconButton(systemImage: store.data.calendar == nil ? "calendar.badge.plus" : "calendar", label: "Your calendar") { calendarOpen = true }
            }
            .padding(.horizontal, Metrics.gutter)

            TabView(selection: $stripWeek.animation(.snappy)) {
                weekStrip(.this).tag(Week.this)
                weekStrip(.next).tag(Week.next)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 74)
        }
        .padding(.top, Space.s)
        .padding(.bottom, Space.m)
        .background(Color.hearthCard.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { Rectangle().fill(Color.hearthLine).frame(height: 1) }
    }

    private func weekStrip(_ week: Week) -> some View {
        let busy = store.household?.busy[week] ?? []
        return HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { d in
                let ref = DayRef(week: week, day: d)
                let past = !Days.isEditable(week, d)
                let isToday = week == .this && d == Days.today
                let isSelected = selected == ref
                Button { if !past { selected = ref } } label: {
                    VStack(spacing: Space.s) {
                        Text(Days.short[d].uppercased()).font(.hearthData)
                        Text("\(Calendar.current.component(.day, from: Days.date(week, d)))")
                            .font(.system(.title3, weight: isToday || isSelected ? .bold : .regular))
                            .foregroundStyle(isSelected ? Color.hearthOnAction : Color.hearthInk)
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(isSelected ? Color.hearthAction : isToday ? Color.lilac : .clear))
                        Circle().fill(busy.contains(d) ? Palette.tangerine : .clear).frame(width: 5, height: 5)
                    }
                    .foregroundStyle(Color.hearthInk)
                    .opacity(past ? 0.35 : 1)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .disabled(past)
                .accessibilityLabel("\(Days.long(Days.date(week, d)))\(busy.contains(d) ? ", busy night" : "")")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, Space.m)
        .sensoryFeedback(.selection, trigger: selected)
    }

    private func jump(_ week: Week) {
        withAnimation(.snappy) { stripWeek = week }
        selected = DayRef(week: week, day: week == .this ? Days.today : 0)
    }

    // MARK: Agenda

    @ViewBuilder private func agenda(_ planner: Planner) -> some View {
        let slots = Slot.allCases.filter { s in planner.profile.meals.contains(s) }
        LazyVStack(alignment: .leading, spacing: Space.m, pinnedViews: []) {
            if store.data.calendar == nil { connectRow }

            sectionHeader("This week", detail: nil)
            ForEach(Days.today..<7, id: \.self) { d in dayCard(planner, .this, d, slots) }

            let next = planner.weekGroceries(store.plan(.next))
            sectionHeader(store.data.nextApproved ? "Next week" : "Next week · draft",
                          detail: "\(next.items.count) to buy · \(money(next.cost))")
            if store.data.nextApproved {
                Label("Approved. Your list and coupons are ready.", systemImage: "checkmark.circle.fill")
                    .font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                    .padding(Space.l).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Color.mintTint))
            } else {
                ApprovalCard(message: "I drafted next week from your answers, your busy nights, what's in the pantry and this week's deals. Swap anything you like, then approve it.",
                             approveLabel: "Approve week",
                             approve: { withAnimation(.snappy) { store.approveNext() } },
                             dismiss: { store.openChat("For next week, ") })
            }
            ForEach(0..<7, id: \.self) { d in dayCard(planner, .next, d, slots) }
        }
    }

    private func sectionHeader(_ title: String, detail: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.uppercased()).font(.hearthData.weight(.semibold))
            Spacer()
            if let detail { Text(detail.uppercased()).font(.hearthData) }
        }
        .foregroundStyle(Color.hearthInk)
        .padding(.top, Space.m)
        .padding(.horizontal, Space.xs)
    }

    private var connectRow: some View {
        Button { calendarOpen = true } label: {
            HStack(spacing: Space.m) {
                IconSquare(symbol: "calendar.badge.plus", tint: .lilac)
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Add your calendar").font(.hearthHeadline)
                    Text("Grandma plans quick dinners on busy nights.").font(.hearthCaption)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(Color.hearthInk)
            .padding(Space.l)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Color.hearthCard))
            .softShadow(0.5)
        }
        .buttonStyle(.plain)
    }

    /// One day: date column on the left, then busy time and meals, each row with a tinted icon square
    private func dayCard(_ planner: Planner, _ week: Week, _ d: Int, _ slots: [Slot]) -> some View {
        let date = Days.date(week, d)
        let meals = store.plan(week)[d]
        let busyBlocks = store.data.calendar.map { BusyNights.blocks($0.blocks, on: date) } ?? []
        let toldBusy = planner.profile.busyDays.contains(d)
        let isToday = week == .this && d == Days.today
        let shownSlots = slots + meals.map(\.slot).filter { !slots.contains($0) }

        return HStack(alignment: .top, spacing: 0) {
            VStack(spacing: Space.xs) {
                Text(isToday ? "TODAY" : Days.short[d].uppercased()).font(.hearthData)
                Text(date.formatted(.dateTime.day(.twoDigits))).font(.system(.title, weight: .bold))
            }
            .foregroundStyle(Color.hearthInk)
            .frame(width: 64)
            .padding(.top, Space.l)

            Rectangle().fill(Color.hearthLine).frame(width: 1).padding(.vertical, Space.m)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(busyBlocks.enumerated()), id: \.offset) { _, b in
                    row(title: "Busy", subtitle: BusyNights.describe(b, on: date), square: IconSquare(symbol: "bolt.fill", tint: .tangerineTint))
                }
                if busyBlocks.isEmpty && toldBusy {
                    row(title: "Busy night", subtitle: "You said \(Days.names[d])s are busy", square: IconSquare(symbol: "bolt.fill", tint: .tangerineTint))
                }
                ForEach(shownSlots, id: \.self) { slot in
                    if let m = meals.first(where: { $0.slot == slot }), let r = Catalog.recipe(m.recipeId) {
                        row(title: r.name, subtitle: "\(slot.rawValue) · \(r.minutes) min\(missing(planner, r))",
                            link: RecipeRoute(recipeId: r.id, week: week, day: d, slot: slot),
                            square: IconSquare(symbol: "arrow.triangle.2.circlepath", tint: tint(slot), action: {
                                swapping = SwapTarget(week: week, day: d, slot: slot)
                            }, label: "Swap \(slot.rawValue.lowercased())"))
                    } else {
                        row(title: "No \(slot.rawValue.lowercased())", subtitle: "Tap + to add one", faded: true,
                            square: IconSquare(symbol: "plus", tint: tint(slot), action: {
                                swapping = SwapTarget(week: week, day: d, slot: slot)
                            }, label: "Add \(slot.rawValue.lowercased())"))
                    }
                }
            }
            .padding(.leading, Space.m)
            .padding(.trailing, Space.m)
        }
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Color.hearthCard))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
            .strokeBorder(selected == DayRef(week: week, day: d) ? Color.hearthAction.opacity(0.35) : .clear, lineWidth: 1.5))
        .softShadow(0.5)
        .id(DayRef(week: week, day: d))
    }

    /// A row in a day card. With a link, the text opens the recipe; the square is its own button beside it.
    private func row(title: String, subtitle: String, faded: Bool = false, link: RecipeRoute? = nil, square: IconSquare) -> some View {
        let text = HStack {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title).font(.hearthHeadline).multilineTextAlignment(.leading)
                Text(subtitle).font(.hearthCaption)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.hearthInk)
        .opacity(faded ? 0.6 : 1)
        .contentShape(Rectangle())
        return HStack(spacing: Space.m) {
            if let link {
                NavigationLink(value: link) { text }.buttonStyle(.plain)
            } else {
                text
            }
            square
        }
        .padding(.vertical, Space.m)
    }

    private func missing(_ planner: Planner, _ r: Recipe) -> String {
        let n = planner.coverage(r).missing.count
        return n == 0 ? "" : " · \(n) to buy"
    }

    private func tint(_ slot: Slot) -> Color {
        switch slot { case .breakfast: .sunTint; case .lunch: .mintTint; case .dinner: .lilac }
    }
}

/// A tinted rounded square with a symbol, like the event icons in a calendar. Tappable when it has an action.
struct IconSquare: View {
    let symbol: String
    let tint: Color
    var action: (() -> Void)? = nil
    var label = ""

    var body: some View {
        let square = Image(systemName: symbol)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Color.hearthInk)
            .frame(width: 44, height: 44)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint))
        if let action {
            Button(action: action) { square }.buttonStyle(.plain).accessibilityLabel(label)
        } else {
            square.accessibilityHidden(true)
        }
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
            VStack(alignment: .leading, spacing: Space.l) {
                Text(current.map { "Instead of \($0.name.lowercased())" } ?? "\(target.slot.rawValue) for \(Days.label(target.week, target.day).lowercased())")
                    .font(.hearthTitle).foregroundStyle(Color.hearthInk)
                if alts.isEmpty {
                    Text("Nothing else fits this slot right now.").font(.hearthBody).foregroundStyle(Color.hearthInk)
                }
                ForEach(alts, id: \.recipe.id) { a in
                    CardSurface(padding: 16) {
                        VStack(alignment: .leading, spacing: Space.m) {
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
