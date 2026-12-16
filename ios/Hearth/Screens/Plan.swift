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
    @State private var openEvent: BusyBlock?
    @State private var calendarOpen = DebugLaunch.flag("calendar")
    /// Grandma's swaps since Plan was last opened: marked for this visit, then forgotten
    @State private var justChanged: [AppStore.PlanChange] = []
    @State private var swapToast: String?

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
                        .tourScroll { id in if id == "plan.today" { proxy.scrollTo(DayRef(week: .this, day: Days.today), anchor: .top) } }
                        // First visit after Grandma swapped something: take what changed, mark it, and go to it
                        .onAppear {
                            guard !store.grandmaChanges.isEmpty else { return }
                            justChanged = store.grandmaChanges
                            store.clearGrandmaChanges()
                            if let first = justChanged.min(by: { ($0.week == .this ? 0 : 7) + $0.day < ($1.week == .this ? 0 : 7) + $1.day }) {
                                Task {
                                    try? await Task.sleep(for: .milliseconds(300))
                                    withAnimation(.snappy) { proxy.scrollTo(DayRef(week: first.week, day: first.day), anchor: .top) }
                                    // Seen: the toast and the marks stay 3 seconds, then fade
                                    try? await Task.sleep(for: .milliseconds(400))
                                    withAnimation(.snappy) { swapToast = toastText(justChanged) }
                                    try? await Task.sleep(for: .seconds(3))
                                    withAnimation(.easeOut) { swapToast = nil; justChanged = [] }
                                }
                            }
                        }
                        .onDisappear { justChanged = []; swapToast = nil }
                    }
                }
            }
            .background(Color.hearthBackground)
            // Grandma's swap, said once: same mint pill as Today's "Done", just above the tab bar
            .overlay(alignment: .bottom) {
                if let swapToast {
                    Label(swapToast, systemImage: "arrow.up.arrow.down").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                        .padding(.horizontal, Space.l).padding(.vertical, Space.m)
                        .background(Capsule().fill(Color.mintTint)).softShadow(0.5)
                        .padding(.horizontal, Metrics.gutter).padding(.bottom, Space.m)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .sensoryFeedback(.success, trigger: swapToast)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task {
                await store.refreshCalendar()
                // `-event "<title>"`: opens that calendar event's sheet, for screenshots
                if let t = DebugLaunch.value("event") { openEvent = store.data.calendar?.blocks.first { $0.title == t } }
            }
            .sheet(item: $swapping) { t in SwapSheet(target: t).presentationDetents([.medium, .large]) }
            .sheet(item: $openEvent) { e in EventSheet(event: e).presentationDetents([.medium, .large]) }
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
            .frame(height: 66)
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
                            .foregroundStyle(busy.contains(d) ? Color.hearthBusy : Color.hearthInk)
                        Text("\(Calendar.current.component(.day, from: Days.date(week, d)))")
                            .font(.system(.title3, weight: isToday || isSelected ? .bold : .regular))
                            .foregroundStyle(isSelected ? Color.hearthOnAction : busy.contains(d) ? Color.hearthBusy : Color.hearthInk)
                            .frame(width: 42, height: 42)
                            .background(Circle().fill(isSelected ? Color.hearthAction : isToday ? Color.lilac : .clear))
                    }
                    .foregroundStyle(Color.hearthInk)
                    .opacity(past ? 0.35 : 1)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .disabled(past)
                .accessibilityLabel("\(Days.long(Days.date(week, d)))\(busy.contains(d) ? ", busy day" : "")")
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
            // The recipe book ran out of dishes that fit (a strict diet, allergies): say so, don't repeat one dish all week
            let short = planner.shortfall(store.plan(.this), .this, fromDay: Days.today) + (store.data.nextApproved ? 0 : planner.shortfall(store.plan(.next), .next))
            if short > 0 {
                HStack(alignment: .top, spacing: Space.m) {
                    GrandmaView().frame(width: 28)
                    Text("My recipe book is short on dishes that fit your household, so \(short == 1 ? "1 meal is" : "\(short) meals are") left open rather than repeating the same dish. Tap + on an open meal, or ask me for ideas.")
                        .font(.hearthBody).foregroundStyle(Color.hearthInk)
                }
                .padding(.vertical, Space.xs)
            }

            sectionHeader("This week", detail: nil)
            ForEach(Days.today..<7, id: \.self) { d in dayCard(planner, .this, d, slots).tourSpot(d == Days.today ? "plan.today" : nil) }

            let next = planner.weekGroceries(store.plan(.next))
            sectionHeader(store.data.nextApproved ? "Next week" : "Next week · draft",
                          detail: "\(next.items.count) to buy · \(money(next.cost))")
            if store.data.nextApproved {
                Label { Text("Approved. Your list and coupons are ready.") } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.mint)
                }
                .font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                .padding(.horizontal, Space.xs)
            } else {
                ApprovalCard(message: "I drafted next week from your answers, your busy days, what's in the pantry and this week's deals. " + budgetLine(planner) + " Swap anything you like, then approve it.",
                             approveLabel: "Approve week",
                             approve: { withAnimation(.snappy) { store.approveNext() } },
                             dismiss: { store.openChat("For next week, ", from: "plan:next-week") })
            }
            ForEach(0..<7, id: \.self) { d in dayCard(planner, .next, d, slots) }
        }
    }

    /// Stores never ring up exactly on budget: say how close it is, a little over or under
    private func budgetLine(_ planner: Planner) -> String {
        let (cost, diff) = planner.budgetCheck(store.plan(.next))
        let budget = money(Double(planner.profile.budget))
        if abs(diff) < 2 { return "Groceries come to about \(money(cost)), right on your \(budget) budget." }
        return "Groceries come to about \(money(cost)), \(money(abs(diff))) \(diff > 0 ? "over" : "under") your \(budget) budget."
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
                    Text("Grandma plans quick or made-ahead meals on busy days.").font(.hearthCaption)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(Color.hearthInk)
            .padding(Metrics.cardPadding)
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
            .padding(.leading, Space.xs)
            .padding(.top, Metrics.cardPadding)

            Rectangle().fill(Color.hearthLine).frame(width: 1).padding(.vertical, Space.m)

            VStack(alignment: .leading, spacing: 0) {
                // The day's events by name; tapping one shows it and what Grandma did about it
                ForEach(busyBlocks) { b in
                    let reading = EventRead.read(b)
                    let original = store.data.calendar?.blocks.first { $0.title == b.title && $0.start <= b.start && $0.end >= b.end } ?? b // uncut, for the sheet
                    row(title: b.title ?? "Busy",
                        subtitle: ([BusyNights.describe(b, on: date)] + [b.location].compactMap { $0 }.filter { !$0.isEmpty }).joined(separator: " · "),
                        faded: !b.takesTime, tap: { openEvent = original },
                        square: IconSquare(symbol: reading.out != nil ? "fork.knife" : reading.potluck ? "takeoutbag.and.cup.and.straw.fill" : "calendar",
                                           tint: b.takesTime ? .tangerineTint : .lilac, action: { openEvent = original }, label: "About \(b.title ?? "this event")"))
                }
                if !busyBlocks.contains(where: \.takesTime) && toldBusy {
                    row(title: "Busy day", subtitle: "You said \(Days.names[d])s are busy", square: IconSquare(symbol: "clock.fill", tint: .tangerineTint))
                }
                ForEach(shownSlots, id: \.self) { slot in
                    if let m = meals.first(where: { $0.slot == slot }), let r = Catalog.recipe(m.recipeId) {
                        let change = justChanged.first { $0.week == week && $0.day == d && $0.slot == slot && $0.to == r.id }
                        row(title: r.name, subtitle: "\(slot.rawValue) · \(r.minutes) min\(missing(planner, r))",
                            thumb: r, swapped: change != nil,
                            link: RecipeRoute(recipeId: r.id, week: week, day: d, slot: slot),
                            square: IconSquare(symbol: "arrow.up.arrow.down", tint: tint(slot), action: {
                                swapping = SwapTarget(week: week, day: d, slot: slot)
                            }, label: "Swap \(slot.rawValue.lowercased())"))
                    } else if let event = planner.household.eatingOut(week, d, slot) {
                        // The calendar says they're out: nothing planned or bought, but they can still add one
                        row(title: "Eating out", subtitle: "\(slot.rawValue) · \(event)", faded: true,
                            square: IconSquare(symbol: "plus", tint: tint(slot), action: {
                                swapping = SwapTarget(week: week, day: d, slot: slot)
                            }, label: "Plan \(slot.rawValue.lowercased()) anyway"))
                    } else {
                        row(title: "No \(slot.rawValue.lowercased())", subtitle: "Tap + to add one", faded: true,
                            square: IconSquare(symbol: "plus", tint: tint(slot), action: {
                                swapping = SwapTarget(week: week, day: d, slot: slot)
                            }, label: "Add \(slot.rawValue.lowercased())"))
                    }
                }
            }
            // Clear of the rounded corners: the swap squares sit at the card's corners otherwise
            .padding(.leading, Space.l)
            .padding(.trailing, Metrics.cardPadding)
            .padding(.vertical, Space.s)
        }
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Color.hearthCard))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
            .strokeBorder(selected == DayRef(week: week, day: d) ? Color.hearthAction.opacity(0.35) : .clear, lineWidth: 1.5))
        .softShadow(0.5)
        .id(DayRef(week: week, day: d))
    }

    /// What the toast says: the swap itself when there's one, a count when there are more
    private func toastText(_ changes: [AppStore.PlanChange]) -> String {
        guard changes.count == 1, let c = changes.first, let to = Catalog.recipe(c.to)?.name else {
            return "Grandma swapped \(changes.count) meals"
        }
        if let from = c.from.flatMap(Catalog.recipe)?.name { return "Grandma swapped \(from.lowercased()) for \(to.lowercased())" }
        return "Grandma added \(to.lowercased())"
    }

    /// A row in a day card. With a link, the text opens the recipe; the square is its own button beside it.
    /// `thumb` puts the recipe's photo in front; `swapped` marks a meal Grandma just changed (for a few seconds)
    private func row(title: String, subtitle: String, faded: Bool = false, thumb: Recipe? = nil, swapped: Bool = false, link: RecipeRoute? = nil, tap: (() -> Void)? = nil, square: IconSquare) -> some View {
        let text = HStack(spacing: Space.m) {
            if let thumb { RecipeThumb(source: store.photo(for: thumb.id), placeholder: thumb.placeholder, size: 48) }
            VStack(alignment: .leading, spacing: Space.xs) {
                if swapped { Chip(text: "Swapped", kind: .atHome, symbol: "arrow.up.arrow.down").transition(.opacity) }
                Text(title).font(.hearthHeadline).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text(subtitle).font(.hearthCaption).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.hearthInk)
        .opacity(faded ? 0.6 : 1)
        .contentShape(Rectangle())
        return HStack(spacing: Space.m) {
            if let link {
                NavigationLink(value: link) { text }.buttonStyle(.plain)
            } else if let tap {
                Button(action: tap) { text }.buttonStyle(.plain)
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
        switch slot { case .breakfast: .sunTint; case .lunch: .mintTint; case .snack: Color.lilac.opacity(0.5); case .dinner: .lilac }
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
                    CardSurface {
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
                // Nothing here they fancy: Grandma can find or suggest something else in chat
                Button {
                    let day = Days.label(target.week, target.day)
                    let when = "\(day == "Today" ? "today" : day)'s \(target.slot.rawValue.lowercased())"
                    let draft = current.map { "Instead of \($0.name.lowercased()) for \(when), I'd like " } ?? "For \(when), I'd like "
                    dismiss()
                    Task {
                        try? await Task.sleep(for: .milliseconds(450)) // one sheet closes before chat opens
                        store.openChat(draft, from: "plan:swap")
                    }
                } label: {
                    Label("Ask Grandma for something else", systemImage: "bubble.left.fill")
                }
                .buttonStyle(.hearth(.secondary, fullWidth: true))
            }
            .padding(Metrics.gutter)
        }
        .background(Color.hearthBackground)
        .sensoryFeedback(.success, trigger: store.plan(target.week)[target.day])
    }
}
