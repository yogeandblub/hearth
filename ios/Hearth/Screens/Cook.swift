import SwiftUI

/// Where "Start cooking" goes
struct CookRoute: Hashable {
    let recipeId: String
    var week: Week = .this
    var day: Int = Days.today
}

/**
 * Cooking a recipe, laid out like a recipe blog post: a big photo, the title and a byline, Grandma's
 * short intro (from her real reasons for picking it), a "Jump to recipe" button, the time and servings,
 * then ingredients and steps you can tick off as you go, and her notes at the end.
 * Information sits flat on the page; the screen stays awake while it's open.
 */
struct CookScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let route: CookRoute
    @State private var gathered: Set<String> = []
    @State private var done: Set<Int> = []
    /// The page runs under the status bar, so "Jump to recipe" stops a little below the top, clear of the back button
    private static let belowBar = UnitPoint(x: 0.5, y: 0.14)

    var body: some View {
        if let r = Catalog.recipe(route.recipeId), let planner = store.planner {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        RecipePhoto(source: store.photo(for: r.id), placeholder: r.placeholder)
                            .frame(height: 300)
                            .clipped()
                        post(r, planner, jump: { withAnimation(.snappy) { proxy.scrollTo("recipe", anchor: Self.belowBar) } })
                            .padding(.horizontal, Metrics.gutter)
                            .padding(.top, Space.xl)
                            .padding(.bottom, Space.xxxl)
                    }
                }
                .ignoresSafeArea(edges: .top)
                .task {
                    // `-jump YES` scrolls to the recipe (for screenshots)
                    if DebugLaunch.flag("jump") { try? await Task.sleep(for: .milliseconds(400)); proxy.scrollTo("recipe", anchor: Self.belowBar) }
                }
            }
            .background(Color.hearthBackground)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
            .sensoryFeedback(.selection, trigger: gathered.count + done.count)
        } else {
            Text("Recipe not found").font(.hearthTitle).foregroundStyle(Color.hearthInk)
        }
    }

    private func post(_ r: Recipe, _ planner: Planner, jump: @escaping () -> Void) -> some View {
        let reasons = planner.whyPicked(r, route.week, route.day)
        return VStack(alignment: .leading, spacing: Space.xl) {
            // Kicker, title, byline
            VStack(alignment: .leading, spacing: Space.m) {
                Text(r.tags.prefix(3).map { $0.replacingOccurrences(of: "-", with: " ").uppercased() }.joined(separator: " · "))
                    .font(.hearthData)
                Text(r.name).font(.hearthHero).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Space.s) {
                    GrandmaView(isIdle: false).frame(width: 28)
                    Text("From Grandma's kitchen · \(Days.label(route.week, route.day))").font(.hearthCaption)
                }
            }

            // The intro, in Grandma's words
            if !reasons.isEmpty {
                Text(intro(reasons)).font(.hearthBody).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
            }

            Button(action: jump) { Label("Jump to recipe", systemImage: "arrow.down") }
                .buttonStyle(.hearthSecondary)

            // The recipe itself. A zero-height marker sits at its top for "Jump to recipe".
            Color.clear.frame(height: 0).id("recipe")
            VStack(alignment: .leading, spacing: Space.xl) {
                summary(r)
                Divider().overlay(Color.hearthLine)
                ingredients(r)
                Divider().overlay(Color.hearthLine)
                steps(r)
                let tips = notes(r, planner)
                if !tips.isEmpty {
                    Divider().overlay(Color.hearthLine)
                    VStack(alignment: .leading, spacing: Space.m) {
                        HStack(spacing: Space.s) {
                            GrandmaView(isIdle: false).frame(width: 28)
                            Text("Grandma's notes").font(.hearthTitle)
                        }
                        ForEach(tips, id: \.self) { Text($0).font(.hearthBody).fixedSize(horizontal: false, vertical: true) }
                    }
                }
                Button("Done cooking") { dismiss() }.buttonStyle(.hearthPrimary)
                    .padding(.top, Space.s)
            }
        }
        .foregroundStyle(Color.hearthInk)
    }

    /// Three facts across the top of the recipe, like a recipe card's header
    private func summary(_ r: Recipe) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            fact("Total time", "\(r.minutes) min", "clock.fill")
            fact("Serves", "\(r.servings)", "person.2.fill")
            fact("Ingredients", "\(r.ingredients.count)", "basket.fill")
        }
    }

    private func fact(_ label: String, _ value: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Image(systemName: symbol).font(.system(size: 15, weight: .semibold))
            Text(value).font(.hearthNumber)
            Text(label).font(.hearthCaption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func ingredients(_ r: Recipe) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("Ingredients").font(.hearthTitle)
                Spacer()
                Text("\(gathered.count) of \(r.ingredients.count)").font(.hearthData)
            }
            ForEach(r.ingredients, id: \.self) { i in
                let got = gathered.contains(i.key)
                Button { withAnimation(.snappy) { if got { gathered.remove(i.key) } else { gathered.insert(i.key) } } } label: {
                    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                        Image(systemName: got ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20)).foregroundStyle(got ? Palette.mint : Color.hearthInk)
                        Text(i.qty).font(.hearthBody.weight(.semibold)).frame(minWidth: 64, alignment: .leading)
                        Text(i.name).font(.hearthBody).strikethrough(got)
                        Spacer(minLength: 0)
                    }
                    .opacity(got ? 0.5 : 1)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(got ? .isSelected : [])
            }
        }
    }

    private func steps(_ r: Recipe) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text("Instructions").font(.hearthTitle)
            ForEach(Array(r.steps.enumerated()), id: \.offset) { n, step in
                let finished = done.contains(n)
                Button { withAnimation(.snappy) { if finished { done.remove(n) } else { done.insert(n) } } } label: {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        HStack(spacing: Space.s) {
                            Text("Step \(n + 1)").font(.hearthHeadline.weight(.bold))
                            if finished { Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(Palette.mint) }
                        }
                        Text(step).font(.title3).lineSpacing(3).multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .opacity(finished ? 0.45 : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(finished ? "Done. Tap to mark not done." : "Tap when done")
            }
        }
    }

    /// Grandma's reasons, written as one friendly paragraph
    private func intro(_ reasons: [Planner.Reason]) -> String {
        let lines = reasons.map { $0.text.hasSuffix(".") ? $0.text : $0.text + "." }
        return "I picked this one for you. " + lines.joined(separator: " ")
    }

    /// Notes from what's actually in the kitchen: what to use first and what's still missing
    private func notes(_ r: Recipe, _ planner: Planner) -> [String] {
        var out: [String] = []
        // Substitutions the household agreed with Grandma: the recipe above already uses them
        for sub in Catalog.substitutions where sub.covers(r.id) && Catalog.recipes.first(where: { $0.id == r.id })?.ingredients.contains(where: { $0.key == sub.ingredient }) == true {
            out.append("Made with \(sub.with.lowercased()) instead of \((Catalog.ingredientName(sub.ingredient) ?? sub.ingredient).lowercased()), as we agreed.")
        }
        if let from = r.scaledFrom {
            out.append("I've \(r.servings < from ? "scaled down" : "scaled up") the amounts above for \(r.servings), from the \(from) the recipe makes. The steps still give the full recipe's amounts, so go by the list.")
        }
        for i in r.ingredients {
            if let item = store.pantryByKey[i.key], item.useSoon, let d = item.daysLeft {
                out.append("Use the \(i.name.lowercased()) first: it \(d <= 0 ? "needs using today" : d == 1 ? "has 1 day left" : "has \(d) days left").")
            }
        }
        let missing = planner.coverage(r).missing.map { $0.ingredient.name.lowercased() }
        if !missing.isEmpty {
            out.append("You're missing \(andList(missing)). Check your list before you start.")
        }
        return out
    }
}
