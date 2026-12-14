import SwiftUI

/// "Your kitchen": the household's stickers from Grandma, and everything she knows about you
struct HouseholdScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmReset = false
    @State private var looking: Achievement? = DebugLaunch.value("sticker").flatMap(Achievements.byId)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    KitchenProfile(stickers: store.progress.showcase, earnedCount: Achievements.all.filter(store.progress.isEarned).count)
                        .frame(maxWidth: .infinity).padding(.top, Space.m)
                    stickerBook
                    if let p = store.profile { details(p) }
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, Space.xxxl)
            }
            .background(Color.hearthBackground)
            .toolbar {
                Button("Done") { dismiss() }.tint(Color.hearthInk)
            }
            .sheet(item: $looking) { a in StickerDetail(achievement: a).presentationDetents([.medium]) }
            .fullScreenCover(isPresented: $editing) {
                OnboardingScreen(onFinish: { editing = false })
            }
            .confirmationDialog("Start over? This clears your plan, list, pantry and answers.", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Start over", role: .destructive) { store.reset(); dismiss() }
            }
        }
    }

    /// Every sticker Grandma gives: earned ones in colour, the rest as outlines with how to earn them
    private var stickerBook: some View {
        let progress = store.progress
        let showing = Set(progress.showcase.map(\.id))
        return VStack(alignment: .leading, spacing: Space.l) {
            SectionTitle(text: "Sticker book")
            Text("Tap a sticker you've earned to show it around your kitchen. Up to \(KitchenProgress.maxFeatured) at a time.")
                .font(.hearthBody).foregroundStyle(Color.hearthInk)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.m, alignment: .top), count: 3), spacing: Space.xl) {
                ForEach(Achievements.all) { a in
                    let earned = progress.isEarned(a)
                    Button { looking = a } label: {
                        VStack(spacing: Space.s) {
                            AchievementSticker(art: a.art, size: 86, locked: !earned)
                                .rotationEffect(.degrees(earned ? tilt(a) : 0))
                                .frame(height: 100)
                                .overlay(alignment: .topTrailing) {
                                    if showing.contains(a.id) {
                                        Image(systemName: "star.fill").font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(Palette.indigo).frame(width: 24, height: 24)
                                            .background(Circle().fill(Palette.sun)).overlay(Circle().strokeBorder(.white, lineWidth: 2))
                                    }
                                }
                            Text(a.title).font(.hearthCaption.weight(.semibold)).multilineTextAlignment(.center)
                            if !earned { Text("\(min(progress.count(a.counter), a.goal)) OF \(a.goal)").font(.hearthData) }
                        }
                        .foregroundStyle(Color.hearthInk)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(a.title), \(earned ? (showing.contains(a.id) ? "earned, showing" : "earned") : "not earned yet, \(progress.count(a.counter)) of \(a.goal)")")
                }
            }
        }
    }

    /// A small fixed lean per sticker, so the book looks stuck down by hand
    private func tilt(_ a: Achievement) -> Double {
        let h = a.id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return Double(h % 9) - 4
    }

    private func details(_ p: Profile) -> some View {
        let label = { (k: String) in k.replacingOccurrences(of: "-", with: " ").capitalized }
        return VStack(alignment: .leading, spacing: Space.l) {
            SectionTitle(text: "What Grandma knows")
            StatRow(stats: [("\(p.people)", p.people == 1 ? "person" : "people"), (money(Double(p.budget)), "a week"), ("\(p.busyMinutes)m", "busy nights")])
            CardSurface {
                VStack(alignment: .leading, spacing: Space.l) {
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
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title).font(.hearthData)
            Text(value).font(.hearthBody.weight(.semibold))
        }
        .foregroundStyle(Color.hearthInk)
    }
}

/// One sticker up close: how it was earned (or how to earn it), and a button to show it off
struct StickerDetail: View {
    @Environment(AppStore.self) private var store
    let achievement: Achievement
    @State private var full = false

    var body: some View {
        let progress = store.progress
        let earned = progress.isEarned(achievement)
        let showing = progress.showcase.contains(achievement)
        VStack(spacing: Space.l) {
            AchievementSticker(art: achievement.art, size: 150, locked: !earned)
                .rotationEffect(.degrees(earned ? -4 : 0))
                .padding(.top, Space.xxl)
            VStack(spacing: Space.xs) {
                Text(achievement.title).font(.hearthTitle)
                if let date = progress.earned[achievement.id] {
                    Text("EARNED \(date.formatted(.dateTime.month(.abbreviated).day()).uppercased())").font(.hearthData)
                } else {
                    Text("\(min(progress.count(achievement.counter), achievement.goal)) OF \(achievement.goal)").font(.hearthData)
                }
            }
            Text(achievement.how).font(.hearthBody).multilineTextAlignment(.center)
            if earned {
                Button(showing ? "Take off my kitchen" : "Show on my kitchen") {
                    full = !store.toggleFeatured(achievement)
                }
                .buttonStyle(showing ? .hearthSecondary : .hearthPrimary)
                if full {
                    Text("Five stickers are showing. Take one off first.").font(.hearthCaption)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.hearthInk)
        .padding(.horizontal, Metrics.gutter)
        .frame(maxWidth: .infinity)
        .background(Color.hearthBackground)
        .sensoryFeedback(.success, trigger: showing)
    }
}
