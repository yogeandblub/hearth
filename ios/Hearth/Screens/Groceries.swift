import SwiftUI

/**
 * The grocery list, built from the plan. A plain page (not a system List, which clipped the numbers at
 * the top as they scrolled): the numbers sit flat on the page, each section's groceries in a card.
 * Ticking an item puts it in the basket and it leaves the list; the basket sits at the bottom, folded.
 * A discounted item carries its coupon right underneath it; ticking the item clips it, and the coupon
 * pops out with what you saved (`SavedPop`).
 */
struct ListScreen: View {
    @Environment(AppStore.self) private var store
    @State private var newItem = ""
    @FocusState private var adding: Bool
    /// Ticked a moment ago: shown ticked briefly before it leaves the list
    @State private var leaving: Set<String> = []
    @State private var basketOpen = false
    /// Where each coupon is on screen, so the saving can pop out right in front of it
    @State private var couponFrames: [String: CGRect] = [:]
    @State private var pop: SavedPop.Moment?
    /// Swiped open: the page about why it's on the list
    /// The pages pushed over the list (why an item is on it, then perhaps a recipe). One path, so Back
    /// always returns one page; mixing an item-driven destination with value links popped the wrong page.
    @State private var path = NavigationPath()
    /// Debug launch arguments act once, not every time the list reappears
    @State private var debugDone = false
    @State private var pickingStores = DebugLaunch.flag("stores") // `-tab list -stores YES` opens the store picker
    /// "Grandma found a coupon for …", under the add field for a few seconds
    @State private var found: String?
    /// How far a row has been dragged left, and which one
    @State private var drag: (name: String, x: CGFloat)?
    /// The first visit shows how to swipe, once
    @AppStorage("listSwipeHinted") private var swipeHinted = false
    @State private var hinting = false

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let list = store.groceries {
                    let checked = Set(store.data.checked)
                    let toBuy = list.all.filter { !checked.contains($0.name) }
                    let inBasket = list.all.filter { checked.contains($0.name) }
                    let firstDeal = toBuy.first { $0.dealKey != nil }
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(alignment: .leading, spacing: Space.xxl) {
                                StatRow(stats: [("\(toBuy.count)", "to buy"), (money(cost(toBuy)), "to spend"), (money(saved(list.all)), "saved")])
                                storesLine
                                let own = Set(list.sections.first { $0.id == "you" }?.items.map(\.name) ?? [])

                                ForEach(shown(list.sections)) { section in
                                    let items = section.items.filter { !checked.contains($0.name) }
                                    if !items.isEmpty || section.id == "you" {
                                        VStack(alignment: .leading, spacing: Space.m) {
                                            if section.id.hasPrefix("store:") {
                                                // Shopping around: which store each group is bought at, unmissable
                                                HStack(spacing: Space.s) {
                                                    Image(systemName: "storefront.fill")
                                                    Text(section.title).font(.hearthHeadline)
                                                    if section.id == "store:main" { Chip(text: "Main store", kind: .neutral) }
                                                }
                                                .foregroundStyle(Color.hearthInk)
                                                .accessibilityElement(children: .combine)
                                                .accessibilityAddTraits(.isHeader)
                                            } else {
                                                Text(section.title).font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                                            }
                                            CardSurface {
                                                VStack(alignment: .leading, spacing: 0) {
                                                    ForEach(items) { item in
                                                        swipeable(item, hint: hinting && item.id == toBuy.first?.id) {
                                                            row(item, own: own.contains(item.name), firstDeal: item.id == firstDeal?.id)
                                                        }
                                                            .tourSpot(item.id == toBuy.first?.id ? "list.item" : nil)
                                                            .id(item.id)
                                                            .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .move(edge: .leading))))
                                                        if item.id != items.last?.id { Divider().overlay(Color.hearthLine) }
                                                    }
                                                    if items.isEmpty {
                                                        Text("Nothing yet. Add things above, like coffee or dish soap.")
                                                            .font(.hearthBody).foregroundStyle(Color.hearthInk).padding(.vertical, Space.s)
                                                    }
                                                }
                                            }
                                            if section.id == "you" && !store.data.nextApproved {
                                                Text("Next week's groceries join the list once you approve next week's plan.")
                                                    .font(.hearthCaption).foregroundStyle(Color.hearthInk)
                                            }
                                        }
                                    }
                                }

                                if !inBasket.isEmpty { basket(inBasket) }
                            }
                            .padding(.horizontal, Metrics.gutter)
                            .padding(.top, Space.s)
                            .padding(.bottom, Space.xxl)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        // Short lists don't bounce into empty space under the content
                        .scrollBounceBehavior(.basedOnSize)
                        // Adding sits at the top and stays put while the list scrolls under it
                        .safeAreaInset(edge: .top, spacing: 0) { VStack(spacing: 0) { header; addBar } }
                        // Grandma's tour scrolls to the first grocery, then the first coupon
                        .tourScroll { id in
                            if id == "list.item", let first = toBuy.first { proxy.scrollTo(first.id, anchor: .top) }
                            if id == "list.coupons", let first = firstDeal { proxy.scrollTo(first.id, anchor: .top) }
                        }
                    }
                }
            }
            .background(Color.hearthBackground)
            .overlay {
                if let pop { SavedPop(moment: pop) { if self.pop?.id == pop.id { self.pop = nil } }.id(pop.id) }
            }
            .navigationTitle("List")
            // Our own header (title, share, add) so adding stays pinned while the list scrolls
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: GroceryRoute.self) { GroceryWhyScreen(name: $0.name) }
            .recipeDestinations()
            .task {
                // Show the swipe once: the first row slides left to peek at "Why", then settles back
                guard !swipeHinted, store.groceries?.all.isEmpty == false else { return }
                try? await Task.sleep(for: .milliseconds(900))
                withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { hinting = true }
                try? await Task.sleep(for: .milliseconds(900))
                withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { hinting = false }
                swipeHinted = true
            }
            // Debug builds: `-tick "Mixed berries"` ticks an item a moment after opening (to see the saving pop)
            .task {
                guard !debugDone else { return }
                debugDone = true
                // Debug builds: `-why "Honey"` opens the why-it's-on-the-list page for that grocery
                if let name = DebugLaunch.value("why") { path.append(GroceryRoute(name: name)) }
                if let name = DebugLaunch.value("add") { newItem = name; add() }
                // `-pay YES` puts the first three groceries in the basket and pays for them
                if DebugLaunch.flag("pay"), let items = store.groceries?.all.prefix(3) {
                    for item in items { store.toggleChecked(item.name) }
                    store.checkout()
                }
                guard let name = DebugLaunch.value("tick"), let item = store.groceries?.all.first(where: { $0.name == name }) else { return }
                try? await Task.sleep(for: .milliseconds(1200))
                tick(item)
            }
        }
    }

    private var header: some View {
        HStack {
            Text("List").font(.hearthHero).foregroundStyle(Color.hearthInk).accessibilityAddTraits(.isHeader)
            Spacer()
            if let list = store.groceries, !list.all.isEmpty {
                ShareLink(item: list.all.filter { !store.data.checked.contains($0.name) }.map { "• \($0.name)" }.joined(separator: "\n"),
                          subject: Text("Grocery list")) {
                    Image(systemName: "square.and.arrow.up").font(.system(size: 17, weight: .semibold))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Color.hearthCard)).softShadow(0.5)
                }
                .tint(Color.hearthInk)
                .accessibilityLabel("Share the list")
            }
        }
        .padding(.horizontal, Metrics.gutter).padding(.top, Space.s)
        .background(Color.hearthBackground)
    }

    /// Coupons count once they're clipped
    private func saving(_ item: Planner.ListItem) -> Double {
        guard let key = item.dealKey, store.data.clipped.contains(key) else { return 0 }
        return item.save
    }
    private func cost(_ items: [Planner.ListItem]) -> Double { items.reduce(0) { $0 + max(0, ($1.price ?? 0) - saving($1)) } }
    private func saved(_ items: [Planner.ListItem]) -> Double { items.reduce(0) { $0 + saving($1) } }

    /// Tick: it shows ticked for a moment, then goes into the basket and leaves the list
    private func tick(_ item: Planner.ListItem) {
        guard !leaving.contains(item.name) else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { _ = leaving.insert(item.name) }
        // On sale: the coupon clips itself, and pops out with what you saved
        if let key = item.dealKey, let deal = item.deal, !store.data.clipped.contains(key) {
            store.clip(key)
            if let frame = couponFrames[key] {
                pop = SavedPop.Moment(dealKey: key, deal: deal, store: item.store ?? "the store", amount: item.save, frame: frame)
            }
        }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.snappy) {
                store.toggleChecked(item.name)
                leaving.remove(item.name)
            }
        }
    }

    private func row(_ item: Planner.ListItem, own: Bool, firstDeal: Bool) -> some View {
        let on = leaving.contains(item.name)
        return HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(on ? Palette.mint : Color.hearthInk)
                .contentTransition(.symbolEffect(.replace))
                .sensoryFeedback(.impact(weight: .light), trigger: on)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(alignment: .firstTextBaseline) {
                    Text(item.name).font(.hearthBody.weight(.semibold)).strikethrough(on).foregroundStyle(Color.hearthInk)
                    Spacer(minLength: Space.s)
                    if own {
                        Button { withAnimation(.snappy) { store.removeFromList(item.name) } } label: {
                            Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(Color.hearthInk)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove \(item.name)")
                    }
                }
                // One line, so every row is the same height; the whole story is a swipe away
                if let first = item.forMeals.first {
                    let more = item.forMeals.count - 1
                    Text("For \(first.lowercased())\(more > 0 ? " and \(more) more" : "")")
                        .font(.hearthCaption).foregroundStyle(Color.hearthInk).lineLimit(1)
                }
                if let deal = item.deal, let key = item.dealKey {
                    CouponTicket(dealKey: key, deal: deal, store: item.store ?? "the store")
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { couponFrames[key] = $0 }
                        .opacity(on ? 0 : 1) // it's popping out in front
                        .padding(.top, Space.xs)
                        .tourSpot(firstDeal ? "list.coupons" : nil)
                }
            }
        }
        .padding(.vertical, Space.m)
        .opacity(on ? 0.6 : 1)
        // The whole row ticks it off (the x on your own items is its own button)
        .contentShape(Rectangle())
        .onTapGesture { tick(item) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(item.dealKey != nil ? "Puts it in the basket and clips its coupon" : "Puts it in the basket")
        .accessibilityAction(named: "Put in the basket") { tick(item) }
        .accessibilityAction(named: "Why it's on the list") { path.append(GroceryRoute(name: item.name)) }
    }

    /// Swipe a row left to see why it's on the list. Behind the row: a "Why" tab that slides into view.
    private func swipeable<Row: View>(_ item: Planner.ListItem, hint: Bool, @ViewBuilder row: () -> Row) -> some View {
        let reveal: CGFloat = 84
        let x = hint ? -reveal * 0.7 : (drag?.name == item.name ? drag!.x : 0)
        return ZStack(alignment: .trailing) {
            VStack(spacing: Space.xs) {
                Image(systemName: "info.circle.fill").font(.system(size: 18, weight: .semibold))
                Text("Why").font(.hearthCaption.weight(.bold))
            }
                .foregroundStyle(Color.hearthOnAction)
                .frame(width: reveal).frame(maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: Metrics.innerRadius, style: .continuous).fill(Color.hearthAction))
                .padding(.vertical, Space.s)
                .opacity(x < -4 ? 1 : 0)
                .accessibilityHidden(true)
            row()
                .background(Color.hearthCard)
                .offset(x: x)
        }
        // Slides inside the card: may use the card's padding, never past its edge
        .mask(Rectangle().padding(.horizontal, -Metrics.cardPadding + 2))
        .simultaneousGesture(
            DragGesture(minimumDistance: 16)
                .onChanged { v in
                    // Only sideways drags to the left; up and down is the page scrolling
                    guard abs(v.translation.width) > abs(v.translation.height), v.translation.width < 0 else { return }
                    drag = (item.name, max(v.translation.width, -reveal * 1.4))
                }
                .onEnded { v in
                    let open = v.translation.width < -reveal * 0.6 && abs(v.translation.width) > abs(v.translation.height)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { drag = nil }
                    if open { path.append(GroceryRoute(name: item.name)); swipeHinted = true }
                }
        )
    }

    /// What's already in the basket, folded away; tap one to take it back out
    // MARK: Stores

    /// Where the coupons come from, and a way to pick or change stores
    private var storesLine: some View {
        let names = (store.data.stores ?? []).map(\.name)
        return HStack(spacing: Space.m) {
            Image(systemName: "storefront.fill").font(.system(size: 18, weight: .semibold))
            Text(names.isEmpty ? "Pick your store and Grandma finds its coupons." : "Coupons from \(andList(names))")
                .font(.hearthBody).frame(maxWidth: .infinity, alignment: .leading)
            Button(names.isEmpty ? "Find stores" : "Change") { pickingStores = true }
                .font(.hearthBody.weight(.semibold)).underline()
                .frame(minHeight: 44)
        }
        .foregroundStyle(Color.hearthInk)
        .sheet(isPresented: $pickingStores) { StoresScreen() }
    }

    /**
     * One store: the list as planned (this week, next week, yours). Several: grouped by where to buy,
     * so a deal at another store can't be missed. The main store gets its own deals and everything
     * without one; each other store gets only what's on sale there.
     */
    private func shown(_ sections: [Planner.ListSection]) -> [Planner.ListSection] {
        let stores = (store.data.stores ?? []).map(\.name)
        guard stores.count > 1 else { return sections }
        let all = sections.flatMap(\.items)
        let main = stores[0]
        var out = [Planner.ListSection(id: "store:main", title: "At \(main)", items: all.filter { $0.dealKey == nil || $0.store == main || !stores.contains($0.store ?? "") })]
        for other in stores.dropFirst() {
            let items = all.filter { $0.dealKey != nil && $0.store == other }
            if !items.isEmpty { out.append(Planner.ListSection(id: "store:\(other)", title: "At \(other)", items: items)) }
        }
        return out
    }

    private func basket(_ items: [Planner.ListItem]) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Button { withAnimation(.snappy) { basketOpen.toggle() } } label: {
                HStack {
                    Label("In the basket", systemImage: "basket.fill").font(.hearthHeadline)
                    Text("\(items.count)").font(.hearthHeadline).monospacedDigit()
                    Spacer()
                    Image(systemName: "chevron.down").font(.caption.weight(.bold)).rotationEffect(.degrees(basketOpen ? 180 : 0))
                }
                .foregroundStyle(Color.hearthInk)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(basketOpen ? "Open" : "Folded")
            if basketOpen {
                CardSurface {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(items) { item in
                            Button { withAnimation(.snappy) { store.toggleChecked(item.name) } } label: {
                                HStack(spacing: Space.m) {
                                    Image(systemName: "checkmark.circle.fill").font(.system(size: 26, weight: .semibold)).foregroundStyle(Palette.mint)
                                    Text(item.name).font(.hearthBody).strikethrough()
                                    Spacer()
                                }
                                .foregroundStyle(Color.hearthInk)
                                .padding(.vertical, Space.s)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(item.name), in the basket")
                            .accessibilityHint("Puts it back on the list")
                        }
                    }
                }
                .transition(.opacity)
            }
            // In the basket isn't bought yet. Paying is what tells Grandma it's home: into the pantry it goes
            Button { withAnimation(.snappy) { store.checkout() } } label: {
                Label("I've paid for these", systemImage: "creditcard.fill")
            }
            .buttonStyle(HearthButtonStyle(kind: .primary, fullWidth: true))
            .sensoryFeedback(.success, trigger: store.data.purchases?.count ?? 0)
            Text("Grandma moves them into your pantry, so recipes know they're home, and counts the spend toward this week's budget.")
                .font(.hearthCaption).foregroundStyle(Color.hearthInk)
        }
    }

    /// Pinned under the title: add your own things, and hear about any coupon Grandma finds for them
    private var addBar: some View {
        let field = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.m) {
                TextField("Add an item, like coffee", text: $newItem)
                    .focused($adding)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .padding(.horizontal, Space.l + 2).frame(minHeight: 44)
                    .background(field.fill(Color.hearthCard).overlay(field.strokeBorder(Color.hearthLine)))
                Button(action: add) {
                    Image(systemName: "plus").font(.system(size: 17, weight: .bold))
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Color.hearthAction))
                        .foregroundStyle(Color.hearthOnAction)
                }
                .disabled(newItem.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("Add to list")
            }
            if let found {
                Label(found, systemImage: "tag.fill").font(.hearthCaption.weight(.semibold))
                    .padding(.horizontal, Space.m).padding(.vertical, Space.s)
                    .background(Capsule().fill(Color.mintTint))
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .task(id: found) {
                        try? await Task.sleep(for: .seconds(3))
                        withAnimation(.easeOut) { self.found = nil }
                    }
            }
        }
        .foregroundStyle(Color.hearthInk)
        .padding(.horizontal, Metrics.gutter).padding(.vertical, Space.s)
        .background(Color.hearthBackground)
    }

    private func add() {
        let items = newItem.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if !items.isEmpty { withAnimation { store.addToList(items) } }
        newItem = ""
        // Grandma checks the deals for what was just added
        let deals = items.compactMap { name in store.groceries?.all.first { $0.name == name && $0.deal != nil } }
        if let d = deals.first, let deal = d.deal {
            withAnimation(.snappy) { found = "Grandma found a coupon: \(deal) on \(d.name.lowercased())" }
        }
    }
}
