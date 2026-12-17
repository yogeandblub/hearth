import SwiftUI

/**
 * The grocery list, built from the plan. A plain page (not a system List, which clipped the numbers at
 * the top as they scrolled): the numbers sit flat on the page, each section's groceries in a card.
 * Tapping an item checks it off and sends it to the floating basket. The basket opens its own sheet.
 * A discounted item carries its coupon right underneath it; ticking the item clips it, and the coupon
 * pops out with what you saved (`SavedPop`).
 */
struct ListScreen: View {
    @Environment(AppStore.self) private var store
    @State private var newItem = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var basketOpen = false
    @State private var basketTarget: CGRect?
    @State private var basketHeight: CGFloat = 52
    @State private var listFrame: CGRect = .zero
    @State private var titleFrames: [String: CGRect] = [:]
    @State private var flights: [GroceryFlight] = []
    @State private var arrivals = 0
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
        let groceries = store.groceries
        let checked = Set(store.data.checked)
        NavigationStack(path: $path) {
            Group {
                if let list = groceries {
                    let toBuy = list.all.filter { !checked.contains($0.name) }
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
                                                            .transition(.asymmetric(insertion: .opacity, removal: rowRemoval))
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

                            }
                            .padding(.horizontal, Metrics.gutter)
                            .padding(.top, Space.s)
                            .padding(.bottom, basketHeight + Space.xxl)
                        }
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { listFrame = $0 }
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
            .overlay(alignment: .bottomTrailing) {
                if let groceries {
                    let inBasket = groceries.all.filter { checked.contains($0.name) }
                    let inFlight = Set(flights.map(\.name))
                    GroceryBasketButton(count: inBasket.filter { !inFlight.contains($0.name) }.count,
                                        arrivals: arrivals, targetChanged: { basketTarget = $0 }) {
                        flights.removeAll()
                        basketOpen = true
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { basketHeight = $0 }
                    .padding(.trailing, Metrics.gutter)
                    .padding(.bottom, Space.s)
                }
            }
            .overlay {
                if let basketTarget, !reduceMotion {
                    ForEach(flights) { flight in
                        GroceryFlightView(flight: flight, destination: CGPoint(x: basketTarget.midX, y: basketTarget.midY)) {
                            finishFlight(flight)
                        }
                    }
                }
            }
            .sheet(isPresented: $basketOpen) {
                GroceryBasketSheet()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .sensoryFeedback(.success, trigger: store.data.purchases?.count ?? 0)
            .onDisappear { flights.removeAll() }
            .onChange(of: reduceMotion) { _, reduced in if reduced { flights.removeAll() } }
            .navigationTitle("List")
            // Our own header (title, search to add) so adding stays pinned while the list scrolls
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: GroceryRoute.self) { GroceryWhyScreen(name: $0.name) }
            .recipeDestinations()
            .task {
                // Show the swipe once: the first row slides left to peek at "Why", then settles back
                guard !reduceMotion, !swipeHinted, store.groceries?.all.isEmpty == false else { return }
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
                if let typed = DebugLaunch.value("search") { newItem = typed } // `-search "<text>"`: suggestions as if typed
                // `-pay YES` puts the first three groceries in the basket and pays for them
                if DebugLaunch.flag("pay"), let items = store.groceries?.all.prefix(3) {
                    for item in items { store.putInBasket(item) }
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

    private var rowRemoval: AnyTransition {
        reduceMotion ? .opacity : .offset(x: -GroceryFlight.slideDistance).combined(with: .opacity)
    }

    /// The basket and coupon are saved together. The moving label is only visual feedback.
    private func tick(_ item: Planner.ListItem) {
        guard !store.data.checked.contains(item.name) else { return }
        if !reduceMotion, basketTarget != nil, let frame = titleFrames[item.name],
           listFrame.contains(CGPoint(x: frame.midX, y: frame.midY)) {
            let start = CGPoint(x: max(listFrame.minX + Space.xl, frame.midX - GroceryFlight.slideDistance), y: frame.midY)
            flights.append(GroceryFlight(name: item.name, start: start))
        } else {
            arrivals += 1
        }
        if let key = item.dealKey, let deal = item.deal, !store.data.clipped.contains(key),
           let frame = couponFrames[key] {
            pop = SavedPop.Moment(dealKey: key, deal: deal, store: item.store ?? "the store", amount: item.save, frame: frame)
        }
        withAnimation(.easeOut(duration: GroceryFlight.slideDuration)) {
            store.putInBasket(item)
        }
    }

    private func finishFlight(_ flight: GroceryFlight) {
        guard flights.contains(where: { $0.id == flight.id }) else { return }
        withAnimation(.easeOut(duration: 0.16)) { flights.removeAll { $0.id == flight.id } }
        arrivals += 1
    }

    private func row(_ item: Planner.ListItem, own: Bool, firstDeal: Bool) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: "circle")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Color.hearthInk)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(alignment: .firstTextBaseline) {
                    Text(item.name).font(.hearthBody.weight(.semibold)).foregroundStyle(Color.hearthInk)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { titleFrames[item.name] = $0 }
                        .onDisappear { titleFrames[item.name] = nil }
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
                        .padding(.top, Space.xs)
                        .tourSpot(firstDeal ? "list.coupons" : nil)
                }
            }
        }
        .padding(.vertical, Space.m)
        // The whole row ticks it off (the x on your own items is its own button)
        .contentShape(Rectangle())
        .onTapGesture { tick(item) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { tick(item) }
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

    // MARK: Stores

    /// Where the coupons come from, and a way to pick or change stores
    private var storesLine: some View {
        let names = (store.data.stores ?? []).map(\.name)
        let couponStores = names.filter(Catalog.runsCoupons)
        let line = names.isEmpty ? "Pick your store and Grandma finds its coupons."
            : couponStores.isEmpty ? "\(andList(names)) \(names.count == 1 ? "doesn't" : "don't") run coupons, so there are none to clip."
            : "Coupons from \(andList(couponStores))"
        return HStack(spacing: Space.m) {
            Image(systemName: "storefront.fill").font(.system(size: 18, weight: .semibold))
            Text(line)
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

    /// Pinned under the title: add your own things, and hear about any coupon Grandma finds for them
    private var addBar: some View {
        let onList = Set(store.groceries?.all.map(\.name) ?? [])
        return VStack(alignment: .leading, spacing: Space.s) {
            GrocerySearchField(text: $newItem, placeholder: "Add an item, like coffee", exclude: onList) { name in
                newItem = name
                add()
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
