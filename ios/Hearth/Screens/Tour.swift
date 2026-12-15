import SwiftUI

/**
 * Grandma's welcome tour, once, right after the first onboarding. She walks through the app stop by stop:
 * the tour switches to the right tab, the page scrolls what she's talking about into the clear space above
 * her card, and everything else dims. Her card never moves and never changes size. Where you are is saved
 * (`Data.tourStep`), so closing the app mid-tour picks up at the same stop. Skip ends it.
 */
struct TourOverlay: View {
    @Environment(AppStore.self) private var store
    @Environment(TourSpots.self) private var spots
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var tab: String
    let step: Int
    @State private var grandmaButton: CGRect? // read from the tab bar once it has laid out

    struct Stop {
        let tab: String // the tab shown behind the card
        let title: String
        let symbol: String
        let spot: String // the `tourSpot` id lit up and scrolled to; "grandma" is the tab bar
        let text: String
    }

    /// Coupons get a stop only when there are some to show, so every stop lights something
    private var stops: [Stop] {
        [
            Stop(tab: "today", title: "Today", symbol: "sun.max.fill", spot: "today.tonight",
                 text: "Tonight's dinner, always at the top. Tap it for the recipe, or Start cooking and I'll walk you through it."),
            Stop(tab: "today", title: "Today", symbol: "sun.max.fill", spot: "today.glance",
                 text: "Underneath: what's left of your budget, and what to use up before it goes off."),
            Stop(tab: "plan", title: "Plan", symbol: "calendar", spot: "plan.today",
                 text: "Each day of this week and next. Tap the round button on a meal to swap it for something else."),
            Stop(tab: "list", title: "List", symbol: "checklist", spot: "list.item",
                 text: "Your groceries, written from the plan. Tick things off as they go in the basket."),
        ] + ((store.groceries?.all.contains { $0.dealKey != nil && !store.data.checked.contains($0.name) } ?? false) ? [
            Stop(tab: "list", title: "List", symbol: "checklist", spot: "list.coupons",
                 text: "When something you need is on sale, its coupon sits right under it. Tick the item off and the coupon clips itself."),
        ] : []) + [
            Stop(tab: "pantry", title: "Pantry", symbol: "refrigerator.fill", spot: "pantry.add",
                 text: "Tell me what's in your kitchen with the plus button. I'll cook what's about to go off first."),
            Stop(tab: "today", title: "Ask me", symbol: "bubble.left.fill", spot: "grandma",
                 text: "And I'm always here in the corner. Tap me to swap a meal, find something quick, or tell me what you love."),
        ]
    }

    private var stop: Stop { stops[min(step, stops.count - 1)] }
    private var isLast: Bool { step >= stops.count - 1 }

    var body: some View {
        // Read the safe area first, then draw edge to edge, where local and global coordinates line up
        GeometryReader { g in
            let insets = g.safeAreaInsets
            let hole = rect(for: stop.spot, insets: insets)
            ZStack(alignment: .bottom) {
                veil(hole)
                card.padding(.bottom, insets.bottom + 62) // always here: just above the tab bar
            }
            .ignoresSafeArea()
        }
        .onAppear { show() }
        .onChange(of: step) { show() }
        // The tab bar lays out after the tour first draws, so her button is looked up a moment later
        .task(id: step) {
            try? await Task.sleep(for: .milliseconds(250))
            grandmaButton = GrandmaIcon.buttonFrame()
        }
    }

    /// Switch to the stop's tab and ask its page to scroll the spot into view
    private func show() {
        tab = stop.tab
        spots.focus = stop.spot
    }

    /// The dimmed screen with a hole over the lit element. It follows the element exactly (no animation of
    /// its own), so it stays on the mark while the page scrolls. Taps wait until the tour is done.
    private func veil(_ hole: CGRect?) -> some View {
        Palette.indigo.opacity(0.5)
            .mask {
                ZStack {
                    Rectangle()
                    if let r = hole {
                        RoundedRectangle(cornerRadius: abs(r.width - r.height) < 1 ? r.width / 2 : min(Metrics.cardRadius + 8, r.height / 2), style: .continuous)
                            .frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY)
                            .blendMode(.destinationOut)
                    }
                }
                .compositingGroup()
            }
            .contentShape(Rectangle()).onTapGesture {}
            .accessibilityHidden(true)
    }

    /// Where the spot is on screen, with a little room around it. Small things (a toolbar button) get a
    /// button-sized circle. Grandma's button is inside the system tab bar, which can't report where it is,
    /// so it's read from the tab bar's own views (a circle).
    private func rect(for id: String, insets: EdgeInsets) -> CGRect? {
        let screen = UIScreen.main.bounds
        if id == "grandma" {
            // Just her button: found in the tab bar, else where iOS draws the search-role tab
            let r = grandmaButton
                ?? CGRect(x: screen.maxX - 16 - 62, y: screen.maxY - insets.bottom - 46, width: 62, height: 62)
            let side = max(r.width, r.height) + 16
            return CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side)
        }
        guard let r = spots.frames[id], r.width > 0, r.height > 0, r.intersects(screen) else { return nil }
        if r.width < 40 && r.height < 40 {
            return CGRect(x: r.midX - 30, y: r.midY - 30, width: 60, height: 60)
        }
        return r.insetBy(dx: -12, dy: -12) // room so nothing sits in the cutout's corners
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .center, spacing: Space.m) {
                GrandmaView(isIdle: false).frame(width: 44)
                Label(stop.title, systemImage: stop.symbol)
                    .font(.hearthHeadline)
                    .padding(.horizontal, Space.m).padding(.vertical, Space.s)
                    .background(Capsule().fill(Color.lilac))
                Spacer()
                Text("\(step + 1) of \(stops.count)").font(.hearthCaption)
            }
            // Every stop's text is laid out (hidden) underneath, so the card is always as tall as the longest
            // and never jumps between stops
            ZStack(alignment: .topLeading) {
                ForEach(Array(stops.enumerated()), id: \.offset) { _, s in
                    Text(s.text).hidden().accessibilityHidden(true)
                }
                Text(stop.text).id(step).transition(.opacity)
            }
            .font(.hearthBody).fixedSize(horizontal: false, vertical: true)
            HStack {
                if !isLast { Button("Skip tour") { end() }.buttonStyle(.hearthQuiet) }
                Spacer()
                if step > 0 { Button("Back") { move(-1) }.buttonStyle(.hearthQuiet) }
                Button(isLast ? "Let's cook" : "Next") { isLast ? end() : move(+1) }.buttonStyle(.hearthPrimary)
            }
        }
        .foregroundStyle(Color.hearthInk)
        .padding(Metrics.cardPadding)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Color.hearthCard))
        .softShadow()
        .padding(.horizontal, Space.l)
        .accessibilityElement(children: .contain)
    }

    private func move(_ by: Int) {
        withAnimation(.easeInOut(duration: 0.2)) { store.setTourStep(step + by) }
    }

    private func end() {
        spots.focus = nil
        withAnimation(.easeOut(duration: 0.2)) { store.setTourStep(nil) }
        tab = "today"
        // Then Grandma asks what onboarding left open: where they shop, and an "Other" diet
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            store.afterTour()
        }
    }
}

/// Where the elements Grandma's tour points at are on screen, reported by `tourSpot(_:)`
@Observable @MainActor
final class TourSpots {
    var frames: [String: CGRect] = [:]
    var focus: String? // the spot the tour is on; its page scrolls it into view
}

extension View {
    /// Marks an element the tour can spotlight
    func tourSpot(_ id: String?) -> some View { modifier(TourSpotReporter(id: id)) }
}

private struct TourSpotReporter: ViewModifier {
    let id: String? // nil: not a spot (lets one item of a ForEach be the spot)
    @Environment(TourSpots.self) private var spots: TourSpots?
    @State private var last: CGRect?
    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { r in
                last = r
                if let id, spots?.frames[id] != r { spots?.frames[id] = r }
            }
            // Gone from screen (another tab, or removed): don't leave a ring where it used to be
            .onDisappear { if let id { spots?.frames[id] = nil } }
            // Back on screen. Tabs stay alive when you leave them, so coming back (Back in the tour) doesn't
            // move anything and the geometry callback stays quiet: put the spot back where it was
            .onAppear { if let id, let last, spots?.frames[id] == nil { spots?.frames[id] = last } }
    }
}

extension View {
    /// Lets the tour scroll this page: `scroll` is called with the spot id when the tour arrives at it
    /// (after a moment, so a tab that has just been switched to has laid out)
    func tourScroll(_ scroll: @escaping (String) -> Void) -> some View { modifier(TourScroller(scroll: scroll)) }
}

private struct TourScroller: ViewModifier {
    let scroll: (String) -> Void
    @Environment(TourSpots.self) private var spots: TourSpots?
    func body(content: Content) -> some View {
        content.task(id: spots?.focus) {
            guard let id = spots?.focus else { return }
            try? await Task.sleep(for: .milliseconds(200))
            withAnimation(.snappy) { scroll(id) }
        }
    }
}
