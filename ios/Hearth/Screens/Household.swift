import SwiftUI

/// "Your kitchen": the household's stickers from Grandma, and everything she knows about you
struct HouseholdScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var editing = DebugLaunch.flag("answers") // `-kitchen YES -answers YES` opens Change answers
    @State private var confirmReset = false
    @State private var pickingStores = false
    @State private var looking: Achievement? = DebugLaunch.value("sticker").flatMap(Achievements.byId)
    @State private var lookingMonthly: Achievement? // a monthly sticker: counts are for its month
    @State private var unlocked: String? // a secret recipe just bought, for feedback

    /// `-kitchen YES -pastSheet 2026-11` opens a past sheet (for screenshots)
    @State private var path = NavigationPath(DebugLaunch.value("pastSheet").map { [PastSheetRoute(month: $0)] } ?? [])

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xxl) {
                    // The page says where you are: without it, it opened straight onto this month's sticker sheet
                    Text("Your kitchen").font(.hearthHero).foregroundStyle(Color.hearthInk)
                        .accessibilityAddTraits(.isHeader)
                    thisMonth
                    secretRecipes
                    stickerBook
                    pastSheets
                    if let p = store.profile { details(p) }
                    NavigationLink { PhotoCreditsScreen() } label: {
                        Label("Photo credits", systemImage: "photo.on.rectangle").font(.hearthBody.weight(.semibold))
                    }
                    .foregroundStyle(Color.hearthInk)
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, Space.xxxl)
            }
            .background(Color.hearthBackground)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Done") { dismiss() }.tint(Color.hearthInk)
            }
            .sheet(item: $looking) { a in StickerDetail(achievement: a).presentationDetents([.medium]) }
            .sheet(item: $lookingMonthly) { a in StickerDetail(achievement: a, month: String(a.id.prefix(7))).presentationDetents([.medium]) }
            .navigationDestination(for: PastSheetRoute.self) { r in PastSheetScreen(month: r.month) }
            .recipeDestinations()
            .sheet(isPresented: $pickingStores) { StoresScreen() }
            .sheet(isPresented: $editing) {
                if let p = store.profile { AnswersScreen(profile: p) }
            }
            .confirmationDialog("Start over? This clears your plan, list, pantry and answers.", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Start over", role: .destructive) { store.reset(); dismiss() }
            }
        }
    }

    // MARK: This month's sheet and points

    private var thisMonth: some View {
        let progress = store.progress
        let key = MonthlySheets.key()
        let sheet = MonthlySheets.sheet(key)
        let got = sheet.stickers.filter(progress.isMonthlyEarned).count
        return VStack(alignment: .leading, spacing: Space.l) {
            // Points, flat on the page: information, not an action
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text("\(progress.points)").font(.hearthHero).monospacedDigit()
                Text("points").font(.hearthHeadline)
                Spacer()
            }
            .accessibilityElement(children: .combine)
            Text("Every sticker earns points. Spend them on Grandma's secret recipes.")
                .font(.hearthBody)
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(text: sheet.title)
                    Spacer()
                    Text("\(got) of 5").font(.hearthHeadline).monospacedDigit()
                }
                Text("\(MonthlySheets.monthName(key)) sheet · \(MonthlySheets.daysLeft == 1 ? "last day" : "\(MonthlySheets.daysLeft) days left"). Fill all five for \(MonthlySheets.pointsPerFullSheet) bonus points.")
                    .font(.hearthCaption)
            }
            stickerGrid(sheet.stickers, earned: progress.isMonthlyEarned, count: { progress.monthlyCount(key, $0.counter) }) { lookingMonthly = $0 }
        }
        .foregroundStyle(Color.hearthInk)
    }

    // MARK: Grandma's secret recipes

    private var secretRecipes: some View {
        let progress = store.progress
        let owned = Set(progress.unlockedSecrets ?? [])
        return VStack(alignment: .leading, spacing: Space.l) {
            SectionTitle(text: "Grandma's secret recipes")
            CardSurface {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Catalog.secretRecipes) { r in
                        let have = owned.contains(r.id)
                        HStack(spacing: Space.m) {
                            RecipeThumb(source: have ? store.photo(for: r.id) : .none,
                                        placeholder: have ? r.placeholder : RecipePlaceholder(color: .lilac, symbol: "lock.fill"), size: 48)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.name).font(.hearthHeadline)
                                Text(have ? "In your recipe book" : "\(r.minutes) min · \(MonthlySheets.secretRecipeCost) points").font(.hearthCaption)
                            }
                            Spacer(minLength: Space.s)
                            if have {
                                NavigationLink(value: RecipeRoute(recipeId: r.id)) {
                                    Image(systemName: "chevron.right").font(.system(size: 15, weight: .bold)).frame(width: 44, height: 44)
                                }
                                .accessibilityLabel("Open \(r.name)")
                            } else {
                                Button("Unlock") {
                                    if store.unlockSecret(r.id) { withAnimation(.snappy) { unlocked = r.id } }
                                }
                                .buttonStyle(.hearthSecondary)
                                .disabled(progress.points < MonthlySheets.secretRecipeCost)
                            }
                        }
                        .foregroundStyle(Color.hearthInk)
                        .padding(.vertical, Space.s)
                        if r.id != Catalog.secretRecipes.last?.id { Divider().overlay(Color.hearthLine) }
                    }
                }
            }
            .sensoryFeedback(.success, trigger: unlocked)
            if let unlocked, let r = Catalog.recipe(unlocked) {
                Text("\(r.name) is in your recipe book now. I'll plan it when it fits.").font(.hearthBody).foregroundStyle(Color.hearthInk)
                    .transition(.opacity)
            } else if progress.points < MonthlySheets.secretRecipeCost {
                Text("\(MonthlySheets.secretRecipeCost - progress.points) more points to unlock one.").font(.hearthCaption).foregroundStyle(Color.hearthInk)
            }
        }
    }

    // MARK: Past sheets

    /// Months gone by, with only the stickers that were earned (months with none don't appear)
    @ViewBuilder private var pastSheets: some View {
        let past = store.progress.pastSheets
        if !past.isEmpty {
            VStack(alignment: .leading, spacing: Space.l) {
                SectionTitle(text: "Past sheets")
                CardSurface {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(past, id: \.self) { key in
                            let got = store.progress.earnedStickers(in: key)
                            NavigationLink(value: PastSheetRoute(month: key)) {
                                HStack(spacing: Space.m) {
                                    // A peek at the first earned sticker
                                    if let first = got.first { AchievementSticker(art: first.art, size: 40, locked: false).frame(width: 48) }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(MonthlySheets.sheet(key).title).font(.hearthHeadline)
                                        Text("\(MonthlySheets.monthName(key)) · \(got.count == 5 ? "full sheet" : "\(got.count) \(got.count == 1 ? "sticker" : "stickers")")").font(.hearthCaption)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.system(size: 15, weight: .bold))
                                }
                                .foregroundStyle(Color.hearthInk)
                                .padding(.vertical, Space.s)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if key != past.last { Divider().overlay(Color.hearthLine) }
                        }
                    }
                }
            }
        }
    }

    /// A grid of stickers: earned ones in colour with a small lean, the rest as dashed outlines with progress
    private func stickerGrid(_ stickers: [Achievement], earned: @escaping (Achievement) -> Bool, count: @escaping (Achievement) -> Int,
                             open: @escaping (Achievement) -> Void) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.m, alignment: .top), count: 3), spacing: Space.xl) {
            ForEach(stickers) { a in
                let got = earned(a)
                Button { open(a) } label: {
                    VStack(spacing: Space.s) {
                        AchievementSticker(art: a.art, size: 86, locked: !got)
                            .rotationEffect(.degrees(got ? Self.tilt(a) : 0))
                            .frame(height: 100)
                        Text(a.title).font(.hearthCaption.weight(.semibold)).multilineTextAlignment(.center)
                        if !got { Text("\(min(count(a), a.goal)) OF \(a.goal)").font(.hearthData) }
                    }
                    .foregroundStyle(Color.hearthInk)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(a.title), \(got ? "earned" : "not earned yet, \(count(a)) of \(a.goal)")")
            }
        }
    }

    /// Every sticker Grandma gives: earned ones in colour, the rest as outlines with how to earn them
    private var stickerBook: some View {
        let progress = store.progress
        let earnedCount = Achievements.all.filter(progress.isEarned).count
        return VStack(alignment: .leading, spacing: Space.l) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: "Sticker book")
                Spacer()
                Text("\(earnedCount) of \(Achievements.all.count)").font(.hearthHeadline).monospacedDigit()
                    .foregroundStyle(Color.hearthInk)
                    .accessibilityLabel("\(earnedCount) of \(Achievements.all.count) collected")
            }
            Text("Grandma hands these out as you cook, shop and plan. Tap one to see how to earn it.")
                .font(.hearthBody).foregroundStyle(Color.hearthInk)
            stickerGrid(Achievements.all, earned: progress.isEarned, count: { progress.count($0.counter) }) { looking = $0 }
        }
    }

    /// A small fixed lean per sticker, so the book looks stuck down by hand
    static func tilt(_ a: Achievement) -> Double {
        let h = a.id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return Double(h % 9) - 4
    }

    private func details(_ p: Profile) -> some View {
        let label = { (k: String) in k.replacingOccurrences(of: "-", with: " ").capitalized }
        return VStack(alignment: .leading, spacing: Space.l) {
            SectionTitle(text: "What Grandma knows")
            StatRow(stats: [("\(p.people)", p.people == 1 ? "person" : "people"), (money(Double(p.budget)), "a week"), ("\(p.busyMinutes)m", "busy nights")])
            Group {
                VStack(alignment: .leading, spacing: Space.l) {
                    if let t = p.table {
                        let who = [t.contains("kids") ? "Kids" : nil, t.contains("picky") ? "Picky eaters" : nil].compactMap { $0 }
                        fact("AT THE TABLE", who.isEmpty ? "Grown-ups" : who.joined(separator: ", "))
                    }
                    if let a = p.allergies, !a.isEmpty { fact("ALLERGIES", a.map(Allergies.name).joined(separator: ", ")) }
                    if let diet = Diets.name(p.diet) { fact("DIET", diet) }
                    fact("SHOPS AT", (store.data.stores ?? []).map(\.name).joined(separator: ", ").ifEmpty("Not picked yet"))
                    fact("MEALS", p.meals.isEmpty ? "None" : p.meals.map(\.rawValue).joined(separator: ", "))
                    fact("BUSY NIGHTS", p.busyDays.isEmpty ? "None" : p.busyDays.sorted().map { Days.names[$0] }.joined(separator: ", "))
                    fact("LOVES", p.likes.isEmpty ? "Anything" : p.likes.map(label).joined(separator: ", "))
                    fact("KEEPS OFF THE TABLE", p.avoid.isEmpty ? "Nothing" : p.avoid.map(label).joined(separator: ", "))
                    fact("DOES NOT LIKE", (p.dislikes ?? []).isEmpty ? "Nothing yet" : (p.dislikes ?? []).map(label).joined(separator: ", "))
                    if !p.notes.isEmpty { fact("NOTES", p.notes.joined(separator: "\n")) }
                }
            }
            Text("Tell Grandma about tastes, allergies, time and budget in chat, and she'll remember.")
                .font(.hearthBody).foregroundStyle(Color.hearthInk)
            // Each label stays on one line; Start over sits apart so it isn't tapped by mistake
            HStack(spacing: Space.m) {
                Button("Change answers") { editing = true }.buttonStyle(.hearthSecondary).lineLimit(1).fixedSize()
                Button("Stores") { pickingStores = true }.buttonStyle(.hearthSecondary).lineLimit(1).fixedSize()
            }
            Button("Start over") { confirmReset = true }.buttonStyle(.hearthQuiet).lineLimit(1).fixedSize()
            #if DEBUG
            // Developers only, no confirmation: back to a brand-new install, stickers included
            Button("Reset app (developer)", systemImage: "arrow.counterclockwise") { store.reset(); dismiss() }
                .font(.hearthCaption.weight(.semibold)).buttonStyle(.bordered).tint(Color.hearthInk)
            #endif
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
    var month: String? = nil // a monthly sticker ("2026-12"): earned and counted within that month

    var body: some View {
        let progress = store.progress
        let earnedOn = month == nil ? progress.earned[achievement.id] : progress.sheetEarned?[achievement.id]
        let earned = earnedOn != nil
        let current = month.map { progress.monthlyCount($0, achievement.counter) } ?? progress.count(achievement.counter)
        VStack(spacing: Space.l) {
            AchievementSticker(art: achievement.art, size: 150, locked: !earned)
                .rotationEffect(.degrees(earned ? -4 : 0))
                .padding(.top, Space.xxl)
            VStack(spacing: Space.xs) {
                Text(achievement.title).font(.hearthTitle)
                if let date = earnedOn {
                    Text("EARNED \(date.formatted(.dateTime.month(.abbreviated).day()).uppercased()) · +\(month == nil ? MonthlySheets.pointsPerSticker : MonthlySheets.pointsPerMonthly) POINTS").font(.hearthData)
                } else {
                    Text("\(min(current, achievement.goal)) OF \(achievement.goal)").font(.hearthData)
                }
            }
            Text(achievement.how).font(.hearthBody).multilineTextAlignment(.center)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.hearthInk)
        .padding(.horizontal, Metrics.gutter)
        .frame(maxWidth: .infinity)
        .background(Color.hearthBackground)
    }
}

struct PastSheetRoute: Hashable { let month: String }

/// A past month's sheet: only the stickers that were earned, with when
struct PastSheetScreen: View {
    @Environment(AppStore.self) private var store
    let month: String
    @State private var looking: Achievement?

    var body: some View {
        let got = store.progress.earnedStickers(in: month)
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text(MonthlySheets.monthName(month)).font(.hearthData)
                Text(MonthlySheets.sheet(month).title).font(.hearthHero)
                Text(got.count == 5 ? "A full sheet. Every sticker that month." : "\(got.count) \(got.count == 1 ? "sticker" : "stickers") earned that month.")
                    .font(.hearthBody)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.m, alignment: .top), count: 3), spacing: Space.xl) {
                    ForEach(got) { a in
                        Button { looking = a } label: {
                            VStack(spacing: Space.s) {
                                AchievementSticker(art: a.art, size: 86, locked: false)
                                    .rotationEffect(.degrees(HouseholdScreen.tilt(a)))
                                    .frame(height: 100)
                                Text(a.title).font(.hearthCaption.weight(.semibold)).multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(a.title), earned")
                    }
                }
                .padding(.top, Space.s)
            }
            .foregroundStyle(Color.hearthInk)
            .padding(.horizontal, Metrics.gutter)
            .padding(.bottom, Space.xxl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.hearthBackground)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $looking) { a in StickerDetail(achievement: a, month: month).presentationDetents([.medium]) }
    }
}

/// Credit for the sample recipe photos (CC BY asks for it): photo, who took it, and the licence, with links
struct PhotoCreditsScreen: View {
    var body: some View {
        List(PhotoCredits.all) { c in
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(Catalog.recipe(c.recipeId)?.name ?? c.title).font(.hearthHeadline)
                Link("\u{201C}\(c.title)\u{201D} by \(c.creator)", destination: c.source).font(.hearthBody)
                Link(c.license, destination: c.licenseURL).font(.hearthCaption)
            }
            .foregroundStyle(Color.hearthInk)
            .tint(Color.hearthInk)
            .padding(.vertical, Space.xs)
        }
        .scrollContentBackground(.hidden)
        .background(Color.hearthBackground)
        .navigationTitle("Photo credits")
        .navigationBarTitleDisplayMode(.inline)
    }
}
