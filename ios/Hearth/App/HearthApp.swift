import SwiftUI

@main
struct HearthApp: App {
    @State private var store = AppStore()

    init() {
        // Screen titles in the brand voice: indigo, bold. Navigation bars are UIKit underneath,
        // so they're styled through appearance rather than SwiftUI modifiers.
        let ink = UIColor(Color.hearthInk)
        func bold(_ style: UIFont.TextStyle, _ weight: UIFont.Weight) -> UIFont {
            UIFont.systemFont(ofSize: UIFont.preferredFont(forTextStyle: style).pointSize, weight: weight)
        }
        let nav = UINavigationBar.appearance()
        nav.largeTitleTextAttributes = [.foregroundColor: ink, .font: bold(.largeTitle, .bold)]
        nav.titleTextAttributes = [.foregroundColor: ink, .font: bold(.headline, .semibold)]
        UITabBar.appearance().unselectedItemTintColor = ink
    }

    var body: some Scene {
        WindowGroup {
            RootView().environment(store)
        }
    }
}

/// Four tabs, and Grandma as an action in the tab bar: on iOS 26 she sits in her own circle at the
/// trailing end (the search-role slot). Tapping her opens chat over whatever tab you were on.
/// First launch starts with onboarding.
struct RootView: View {
    @Environment(AppStore.self) private var store
    @State private var tab = DebugLaunch.value("tab") ?? "today"
    @State private var tourSpots = TourSpots()
    @State private var kitOpen = DebugLaunch.value("tab") == "kit"
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    /// Picking Grandma doesn't switch tabs: it opens chat and leaves the current tab selected
    private var selection: Binding<String> {
        Binding(get: { tab }, set: { new in
            if new == "grandma" { store.openChat(from: "tab:\(tab)") } else { tab = new }
        })
    }

    var body: some View {
        @Bindable var store = store
        TabView(selection: selection) {
            Tab("Today", systemImage: "sun.max.fill", value: "today") { TodayScreen() }
            Tab("Plan", systemImage: "calendar", value: "plan") { PlanScreen() }
            Tab("List", systemImage: "checklist", value: "list") { ListScreen() }
            Tab("Pantry", systemImage: "refrigerator.fill", value: "pantry") { PantryScreen() }
            Tab(value: "grandma", role: .search) {
                Color.hearthBackground // never shown: selecting this tab opens the chat sheet instead
            } label: {
                Label { Text("Grandma") } icon: { Image(uiImage: GrandmaIcon.image) }
            }
        }
        .tint(.hearthAction)
        .environment(tourSpots)
        // Grandma's welcome tour, over the tabs, after the first onboarding
        .overlay {
            if let step = store.data.tourStep, store.profile != nil {
                TourOverlay(tab: $tab, step: step).environment(tourSpots).transition(.opacity)
            }
        }
        .sheet(isPresented: $store.chatOpen) { ChatScreen().presentationDetents([.medium, .large]) }
        .fullScreenCover(isPresented: .constant(store.profile == nil)) {
            OnboardingScreen(onFinish: { tab = "today" }) // then Grandma's tour (`tourStep`) takes over
            .environment(store)
        }
        #if DEBUG
        // The component gallery for design review, off the tab bar: launch with `-tab kit`
        .fullScreenCover(isPresented: $kitOpen) { KitScreen().environment(store) }
        #endif
        // Coming back after a long time away: a fresh chat (Grandma keeps what she learned)
        .onChange(of: scenePhase) {
            if scenePhase == .active { store.startFreshChatIfIdle(); GrandmaIcon.installAnimatedFace() }
        }
        // Her blinking face goes into the tab button once the tab bar has laid out (and again if it's rebuilt)
        .task { try? await Task.sleep(for: .milliseconds(400)); GrandmaIcon.installAnimatedFace() }
        .onChange(of: tab) { GrandmaIcon.installAnimatedFace() }
        .onChange(of: colorScheme) { Task { try? await Task.sleep(for: .milliseconds(300)); GrandmaIcon.installAnimatedFace() } }
        .onAppear {
            #if DEBUG
            if DebugLaunch.flag("reset") { store.reset() } // `-reset YES`: launch as a brand-new install
            #endif
            if let n = DebugLaunch.value("tour").flatMap(Int.init) { store.setTourStep(n - 1) } // `-tour <n>`: Grandma's tour at stop n
            if DebugLaunch.flag("afterTour") { store.afterTour() } // what Grandma asks once the tour ends
            if DebugLaunch.value("tab") == "chat" { store.openChat(DebugLaunch.value("draft") ?? "", from: DebugLaunch.value("chatFrom") ?? "tab:today") } // `-draft "<text>"` prefills the field
            // `-finishDraft YES`: finish onboarding with the saved draft's answers, as Plan my week does
            if DebugLaunch.flag("finishDraft"), store.profile == nil, let draft = store.data.onboarding { store.finishOnboarding(draft.profile) }
            if DebugLaunch.flag("sample"), store.profile == nil { store.finishOnboarding(Catalog.sampleProfile, pantry: Catalog.samplePantry()) }
            if DebugLaunch.flag("stickers") { store.debugSetProgress(Achievements.sample) }
            if DebugLaunch.flag("sampleCalendar"), store.data.calendar == nil {
                store.syncCalendar(CalendarSync(source: .sample, blocks: GoogleCalendar.sampleBusy(), syncedAt: .now))
            }
        }
    }
}

/// Grandma's icon for the tab bar, from the designer's SVG (`GrandmaIcon` in the asset catalog). Tab bars
/// tint template images, so it's drawn once at tab-icon size and marked "always original" to keep its colours.
@MainActor
enum GrandmaIcon {
    static let image: UIImage = {
        guard let svg = UIImage(named: "GrandmaIcon") else { return UIImage() }
        let size = CGSize(width: 30, height: 30)
        return UIGraphicsImageRenderer(size: size).image { _ in svg.draw(in: CGRect(origin: .zero, size: size)) }
            .withRenderingMode(.alwaysOriginal)
    }()

    /// Where Grandma's tab button is on screen (see `buttonView()`), or nil if it can't be found
    static func buttonFrame() -> CGRect? {
        guard let v = buttonView(), let window = v.window else { return nil }
        return v.convert(v.bounds, to: window)
    }
}

/// Debug-only launch switches for simulator screenshots, e.g. `-tab plan`, `-sample YES`, `-kitchen YES`
enum DebugLaunch {
    static func flag(_ key: String) -> Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: key)
        #else
        false
        #endif
    }
    static func value(_ key: String) -> String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: key)
        #else
        nil
        #endif
    }
}
