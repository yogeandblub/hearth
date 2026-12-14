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
    @State private var kitOpen = DebugLaunch.value("tab") == "kit"

    /// Picking Grandma doesn't switch tabs: it opens chat and leaves the current tab selected
    private var selection: Binding<String> {
        Binding(get: { tab }, set: { new in
            if new == "grandma" { store.openChat() } else { tab = new }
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
        .sheet(isPresented: $store.chatOpen) { ChatScreen().presentationDetents([.medium, .large]) }
        .fullScreenCover(isPresented: .constant(store.profile == nil)) {
            OnboardingScreen(onFinish: {
                tab = "today"
                store.openChat() // Grandma says hello and asks her first question
            })
            .environment(store)
        }
        #if DEBUG
        // The component gallery for design review, off the tab bar: launch with `-tab kit`
        .fullScreenCover(isPresented: $kitOpen) { KitScreen().environment(store) }
        #endif
        .onAppear {
            if DebugLaunch.value("tab") == "chat" { store.openChat() }
            if DebugLaunch.flag("sample"), store.profile == nil { store.finishOnboarding(Catalog.sampleProfile) }
            if DebugLaunch.flag("stickers") { store.debugSetProgress(Achievements.sample) }
            if DebugLaunch.flag("sampleCalendar"), store.data.calendar == nil {
                store.syncCalendar(CalendarSync(source: .sample, blocks: GoogleCalendar.sampleBusy(), syncedAt: .now))
            }
        }
    }
}

/// Grandma drawn in full colour for the tab bar. Tab bars tint template images, so she is rendered
/// once to a bitmap and marked "always original" to keep her magenta face and indigo hat.
@MainActor
enum GrandmaIcon {
    static let image: UIImage = {
        let r = ImageRenderer(content: GrandmaView(isIdle: false).frame(width: 28, height: 30))
        r.scale = 3
        return (r.uiImage ?? UIImage()).withRenderingMode(.alwaysOriginal)
    }()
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
