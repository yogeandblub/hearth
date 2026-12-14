import SwiftUI

/// "Your kitchen": the household's stickers from Grandma, and everything she knows about you
struct HouseholdScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    KitchenProfile().frame(maxWidth: .infinity).padding(.top, 10)
                    if let p = store.profile { details(p) }
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 40)
            }
            .background(Color.hearthBackground)
            .toolbar {
                Button("Done") { dismiss() }.tint(Color.hearthInk)
            }
            .fullScreenCover(isPresented: $editing) {
                OnboardingScreen(onFinish: { editing = false })
            }
            .confirmationDialog("Start over? This clears your plan, list, pantry and answers.", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Start over", role: .destructive) { store.reset(); dismiss() }
            }
        }
    }

    private func details(_ p: Profile) -> some View {
        let label = { (k: String) in k.replacingOccurrences(of: "-", with: " ").capitalized }
        return VStack(alignment: .leading, spacing: 16) {
            SectionTitle(text: "What Grandma knows")
            StatRow(stats: [("\(p.people)", p.people == 1 ? "person" : "people"), (money(Double(p.budget)), "a week"), ("\(p.busyMinutes)m", "busy nights")])
            CardSurface {
                VStack(alignment: .leading, spacing: 14) {
                    fact("MEALS", p.meals.isEmpty ? "None" : p.meals.map(\.rawValue).joined(separator: ", "))
                    fact("BUSY NIGHTS", p.busyDays.isEmpty ? "None" : p.busyDays.sorted().map { Days.names[$0] }.joined(separator: ", "))
                    fact("LOVES", p.likes.isEmpty ? "Anything" : p.likes.map(label).joined(separator: ", "))
                    fact("KEEPS OFF THE TABLE", p.avoid.isEmpty ? "Nothing" : p.avoid.map(label).joined(separator: ", "))
                    if !p.notes.isEmpty { fact("NOTES", p.notes.joined(separator: "\n")) }
                }
            }
            Text("Tell Grandma about tastes, allergies, time and budget in chat, and she'll remember.")
                .font(.hearthBody).foregroundStyle(Color.hearthInk)
            HStack {
                Button("Change answers") { editing = true }.buttonStyle(.hearthSecondary)
                Spacer()
                Button("Start over") { confirmReset = true }.buttonStyle(.hearthQuiet)
            }
        }
    }

    private func fact(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.hearthData)
            Text(value).font(.hearthBody.weight(.semibold))
        }
        .foregroundStyle(Color.hearthInk)
    }
}
