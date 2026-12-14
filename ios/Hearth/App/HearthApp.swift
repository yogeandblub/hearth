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

/// Four tabs with Grandma floating above them, bottom right, on every tab. First launch starts with onboarding.
struct RootView: View {
    @Environment(AppStore.self) private var store
    @State private var tab = DebugLaunch.value("tab") ?? "today"

    var body: some View {
        @Bindable var store = store
        TabView(selection: $tab) {
            Tab("Today", systemImage: "sun.max.fill", value: "today") { TodayScreen() }
            Tab("Plan", systemImage: "calendar", value: "plan") { PlanScreen() }
            Tab("List", systemImage: "checklist", value: "list") { ListScreen() }
            Tab("Pantry", systemImage: "refrigerator.fill", value: "pantry") { PantryScreen() }
            #if DEBUG
            Tab("Kit", systemImage: "square.grid.2x2.fill", value: "kit") { KitScreen() }
            #endif
        }
        .tint(.hearthAction)
        .overlay(alignment: .bottomTrailing) {
            if store.profile != nil {
                GrandmaButton { store.openChat() }
                    .padding(.trailing, Metrics.gutter)
                    .padding(.bottom, 72) // clear of the tab bar
            }
        }
        .sheet(isPresented: $store.chatOpen) { ChatScreen().presentationDetents([.medium, .large]) }
        .fullScreenCover(isPresented: .constant(store.profile == nil)) {
            OnboardingScreen(onFinish: {
                tab = "today"
                store.openChat() // Grandma says hello and asks her first question
            })
            .environment(store)
        }
        .onAppear {
            if DebugLaunch.value("tab") == "chat" { store.openChat() }
            if DebugLaunch.flag("sample"), store.profile == nil { store.finishOnboarding(Catalog.sampleProfile) }
        }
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
