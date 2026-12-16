import SwiftUI

/**
 * A few quick questions: how many, anyone with special needs at the table (and which allergies, if any),
 * which meals, which nights are busy. Everything else Grandma learns in chat. Shown on first launch, and
 * again from Your kitchen to change the answers.
 */
struct OnboardingScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onFinish: () -> Void = {}

    /// The allergies page only appears when "Allergies" is picked on the page before
    enum Step: Hashable {
        case people, table, allergies, diet, meals, busy, budget, cupboard, stores
        var question: String {
            switch self {
            case .people: "Who are you cooking for?"
            case .table: "Any kids, picky eaters or allergies?"
            case .allergies: "Which allergies?"
            case .diet: "Do you follow a diet?"
            case .meals: "Which meals should I plan?"
            case .busy: "Which days are busy?"
            case .budget: "What's your weekly grocery budget?"
            case .cupboard: "What's already in your cupboard?"
            case .stores: "Where do you shop?"
            }
        }
    }

    @State private var p = Profile(people: 2, meals: [.dinner], likes: [], avoid: [], busyDays: [], busyMinutes: 30, ratings: [:], budget: 100, notes: [])
    @State private var step = 0
    @State private var planning = false
    @State private var typed = "" // "Something else" on the allergies page
    @State private var stores: [GroceryStore] = [] // saved as they're picked, like the other answers
    @State private var cupboard: Set<String> = [] // staples at home, so the first list doesn't buy them again
    @State private var cupboardExtras: [(key: String, name: String)] = [] // found with the cupboard search
    @State private var cupboardSearch = ""
    @State private var otherBudget = "" // typed when none of the amounts fits
    @FocusState private var typing: Bool

    private var steps: [Step] {
        [.people, .table] + (has("allergies") ? [.allergies] : []) + [.diet, .meals, .busy, .budget, .cupboard, .stores]
    }
    private var current: Step { steps[min(step, steps.count - 1)] }
    private var isLast: Bool { step >= steps.count - 1 }
    private func has(_ key: String) -> Bool { p.table?.contains(key) ?? false }

    var body: some View {
        ZStack {
            Color.hearthBackground.ignoresSafeArea()
            if planning { planningView } else { questionsView }
        }
        .foregroundStyle(Color.hearthInk)
        .onAppear {
            if let existing = store.profile { p = existing }
            else if let draft = store.data.onboarding { p = draft.profile; step = min(draft.step, steps.count - 1) }
            if ![60, 80, 100, 120, 150, 200].contains(p.budget) { otherBudget = "\(p.budget)" }
        }
        // Every answer is saved as it's given, so closing the app mid-way picks up at the same question
        .onChange(of: p) { store.saveOnboardingDraft(step: step, profile: p) }
        .onChange(of: step) { store.saveOnboardingDraft(step: step, profile: p) }
        .onChange(of: stores) { store.setStores(stores) }
        .task {
            stores = store.data.stores ?? []
            if let typed = DebugLaunch.value("search") { cupboardSearch = typed }
        }
    }

    private var questionsView: some View {
        VStack(alignment: .leading, spacing: Space.xxl) {
            HStack {
                GrandmaView().frame(width: 52)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(0..<steps.count, id: \.self) { i in
                        Capsule().fill(i <= step ? Color.hearthAction : Color.lilac).frame(width: i == step ? 28 : 10, height: 10)
                    }
                }
                .animation(.snappy, value: step)
                .animation(.snappy, value: steps.count)
                .accessibilityLabel("Question \(step + 1) of \(steps.count)")
            }
            Text(current.question).font(.hearthHero).fixedSize(horizontal: false, vertical: true)
                .id(current).transition(.push(from: .trailing))
            ScrollView { choices.padding(.vertical, Space.xs) }
                .scrollDismissesKeyboard(.interactively)
            HStack(spacing: Space.m) {
                if step > 0 { Button("Back") { go(-1) }.buttonStyle(.hearthQuiet) }
                Spacer()
                Button(isLast ? "Plan my week" : "Next") {
                    if isLast { finish(p, pantry: cupboardPantry) } else { go(+1) }
                }
                .buttonStyle(.hearthPrimary)
                .disabled(current == .meals && p.meals.isEmpty)
            }
        }
        .padding(Metrics.gutter)
    }

    private func go(_ by: Int) {
        if current == .allergies { addTyped() }
        typing = false
        withAnimation(.snappy) { step = max(0, min(steps.count - 1, step + by)) }
    }

    /// One clear label per choice, no captions underneath
    @ViewBuilder private var choices: some View {
        let grid = [GridItem(.flexible(), spacing: Space.m), GridItem(.flexible(), spacing: Space.m)]
        switch current {
        case .people:
            LazyVGrid(columns: grid, spacing: Space.m) {
                ForEach(1...6, id: \.self) { n in
                    choice(on: p.people == n, title: n == 6 ? "6+" : "\(n)", number: true) { p.people = n }
                }
            }
        case .table:
            // Any mix of the three; Skip when none apply
            VStack(spacing: Space.m) {
                ForEach([("kids", "Kids", "figure.and.child.holdinghands"), ("picky", "Picky eaters", "fork.knife"),
                         ("allergies", "Allergies", "allergens")], id: \.0) { key, title, symbol in
                    choice(on: has(key), title: title, symbol: symbol) {
                        var t = p.table ?? []
                        if has(key) { t.removeAll { $0 == key } } else { t.append(key) }
                        p.table = t
                        if key == "allergies" && !t.contains(key) { p.allergies = [] }
                    }
                }
            }
        case .allergies:
            let picked = p.allergies ?? []
            // The five most common, then anything typed that Grandma recognised or kept as written
            let extras = picked.filter { id in !Allergies.common.contains { $0.id == id } }
            VStack(spacing: Space.m) {
                ForEach(Allergies.common, id: \.id) { g in
                    choice(on: picked.contains(g.id), title: g.name) { toggleAllergy(g.id) }
                }
                ForEach(extras, id: \.self) { id in
                    choice(on: true, title: Allergies.name(id)) { toggleAllergy(id) }
                }
                HStack(spacing: Space.m) {
                    TextField("Something else", text: $typed)
                        .font(.hearthHeadline)
                        .focused($typing)
                        .submitLabel(.done)
                        .onSubmit(addTyped)
                    if !typed.trimmingCharacters(in: .whitespaces).isEmpty {
                        Button("Add", action: addTyped).buttonStyle(.hearthQuiet)
                    }
                }
                .padding(.horizontal, Space.l).frame(minHeight: 56)
                .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).fill(Color.hearthCard))
                .softShadow(0.6)
            }
        case .diet:
            // One answer; kept as strictly as an allergy
            VStack(spacing: Space.m) {
                choice(on: p.diet == nil, title: "None", symbol: Diets.noneSymbol) { p.diet = nil }
                ForEach(Diets.all, id: \.id) { d in
                    choice(on: p.diet == d.id, title: d.name, symbol: d.symbol) { p.diet = d.id }
                }
            }
        case .meals:
            VStack(spacing: Space.m) {
                ForEach(Slot.allCases) { s in
                    choice(on: p.meals.contains(s), title: s.rawValue, symbol: s.symbol) {
                        if let i = p.meals.firstIndex(of: s) { p.meals.remove(at: i) } else { p.meals.append(s) }
                    }
                }
            }
        case .cupboard:
            // Long-lasting things most kitchens keep, plus anything searched for; whatever's ticked goes in the pantry
            VStack(alignment: .leading, spacing: Space.l) {
            GrocerySearchField(text: $cupboardSearch, placeholder: "Search for something else",
                               exclude: Set((Self.staples + cupboardExtras).map(\.name))) { name in
                let key = Catalog.ingredientKey(matching: name) ?? name.lowercased().replacingOccurrences(of: " ", with: "-")
                withAnimation(.snappy) {
                    if !(Self.staples + cupboardExtras).contains(where: { $0.key == key }) { cupboardExtras.insert((key, name), at: 0) }
                    cupboard.insert(key)
                }
            }
            LazyVGrid(columns: grid, spacing: Space.m) {
                ForEach(cupboardExtras + Self.staples, id: \.key) { s in
                    choice(on: cupboard.contains(s.key), title: s.name, stretch: true) {
                        if cupboard.contains(s.key) { cupboard.remove(s.key) } else { cupboard.insert(s.key) }
                    }
                }
            }
            }
        case .stores:
            // Optional: with none picked, Grandma asks again after the tour
            VStack(alignment: .leading, spacing: Space.xxl) {
                Text(StoreFinder.why).font(.hearthBody)
                StoreFinder(picked: $stores)
            }
        case .busy:
            // Days they know are busy every week; the calendar adds the ones that change week to week
            VStack(alignment: .leading, spacing: Space.xxl) {
                LazyVGrid(columns: grid, spacing: Space.m) {
                    ForEach(0..<7, id: \.self) { d in
                        choice(on: p.busyDays.contains(d), title: Days.short[d], spoken: Days.names[d]) {
                            if let i = p.busyDays.firstIndex(of: d) { p.busyDays.remove(at: i) } else { p.busyDays.append(d) }
                        }
                    }
                }
                CalendarCard()
            }
        case .budget:
            let presets = [60, 80, 100, 120, 150, 200]
            VStack(alignment: .leading, spacing: Space.xxl) {
                LazyVGrid(columns: grid, spacing: Space.m) {
                    ForEach(presets, id: \.self) { b in
                        choice(on: p.budget == b && otherBudget.isEmpty, title: "$\(b)", number: true, spoken: "\(b) dollars a week") {
                            p.budget = b; otherBudget = ""
                        }
                    }
                }
                HStack(spacing: Space.s) {
                    Text("$").font(.hearthHeadline)
                    TextField("Another amount", text: $otherBudget)
                        .font(.hearthHeadline)
                        .keyboardType(.numberPad)
                        .focused($typing)
                        .onChange(of: otherBudget) {
                            let digits = otherBudget.filter(\.isNumber)
                            if digits != otherBudget { otherBudget = digits }
                            if let n = Int(digits), n > 0 { p.budget = min(n, 2000) }
                        }
                }
                .padding(.horizontal, Space.l).frame(minHeight: 56)
                .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                    .fill(otherBudget.isEmpty ? Color.hearthCard : Color.hearthAction.opacity(0.12)))
                .softShadow(0.6)
                Text("Stores never ring up exactly on budget, so I'll aim for it and tell you if a week comes in a little over or under.")
                    .font(.hearthBody)
            }
        }
    }

    /// Cupboard staples the recipe book uses, most-used first
    static let staples: [(key: String, name: String)] = [
        ("olive-oil", "Olive oil"), ("garlic", "Garlic"), ("onion", "Onions"), ("rice", "Rice"),
        ("pasta", "Pasta"), ("oats", "Rolled oats"), ("honey", "Honey"), ("soy-sauce", "Soy sauce"),
        ("tomatoes", "Canned tomatoes"), ("oregano", "Dried oregano"), ("cumin", "Ground cumin"), ("chili-powder", "Chili powder"),
    ]

    /// What's ticked on the cupboard page, added to whatever the pantry already holds; nil when nothing is ticked
    private var cupboardPantry: [PantryItem]? {
        guard !cupboard.isEmpty else { return nil }
        let have = Set(store.data.pantry.map(\.key))
        return store.data.pantry + (cupboardExtras + Self.staples).filter { cupboard.contains($0.key) && !have.contains($0.key) }
            .map { PantryItem(key: $0.key, name: $0.name, expires: nil) }
    }

    private func toggleAllergy(_ id: String) {
        var a = p.allergies ?? []
        if let i = a.firstIndex(of: id) { a.remove(at: i) } else { a.append(id) }
        p.allergies = a
    }

    /// What was typed ("shrimp and kiwi") is read into allergies: known ones tick their button,
    /// the rest appear as their own ticked rows
    private func addTyped() {
        let found = Allergies.parse(typed)
        guard !found.isEmpty else { return }
        withAnimation(.snappy) {
            var a = p.allergies ?? []
            for id in found where !a.contains(id) { a.append(id) }
            p.allergies = a
            typed = ""
        }
    }

    /// `stretch`: fills its grid row, so a two-line label doesn't leave its neighbour shorter
    private func choice(on: Bool, title: String, number: Bool = false, symbol: String? = nil, spoken: String? = nil, stretch: Bool = false, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { action() } } label: {
            HStack(spacing: Space.m) {
                if let symbol { Image(systemName: symbol).font(.system(size: 20, weight: .semibold)).frame(width: 28) }
                Text(title).font(number ? .hearthNumber : .hearthHeadline)
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22, weight: .semibold))
            }
            .padding(Space.l)
            .frame(maxHeight: stretch ? .infinity : nil)
            .foregroundStyle(on ? Color.hearthOnAction : Color.hearthInk)
            .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).fill(on ? Color.hearthAction : Color.hearthCard))
            .softShadow(on ? 0.4 : 0.6)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityLabel(spoken ?? (number ? (title == "1" ? "Just me" : title == "6+" ? "6 or more people" : "\(title) people") : title))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var planningView: some View {
        VStack(spacing: Space.xl) {
            GrandmaView().frame(width: 120)
            Text("Planning your week").font(.hearthTitle)
            ProgressView().tint(Palette.indigo)
        }
        .transition(.opacity)
    }

    private func finish(_ profile: Profile, pantry: [PantryItem]? = nil) {
        withAnimation { planning = true }
        Task {
            // A short "Grandma at work" moment, skipped when the user prefers less motion
            if !reduceMotion { try? await Task.sleep(for: .seconds(1.6)) }
            store.finishOnboarding(profile, pantry: pantry)
            onFinish()
        }
    }
}
