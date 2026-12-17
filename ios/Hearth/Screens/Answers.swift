import SwiftUI

/**
 * Change answers, laid out like a quiz: every question on one page, each answered with big tiles you
 * tap. It isn't onboarding again (no welcome, no tour, nothing posted in chat). Saving updates the
 * household: next week is redrafted, and if the rest of this week no longer fits (a new diet, an
 * allergy, different busy nights) Today asks before changing it. Grandma can change the same answers
 * when you tell her in chat.
 */
struct AnswersScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var p: Profile
    @State private var typed = ""
    @State private var customBudget: String
    @FocusState private var budgetFocused: Bool

    init(profile: Profile) {
        _p = State(initialValue: profile)
        _customBudget = State(initialValue: GroceryBudgetField.presets.contains(profile.budget) ? "" : String(profile.budget))
    }

    private var answersToSave: Profile? {
        guard !customBudget.isEmpty else { return p }
        guard let amount = Int(customBudget),
              (1...GroceryBudgetField.maximum).contains(amount) || amount == store.profile?.budget else { return nil }
        var answers = p
        answers.budget = amount
        return answers
    }

    private let columns = [GridItem(.flexible(), spacing: Space.m), GridItem(.flexible(), spacing: Space.m)]
    private let three = Array(repeating: GridItem(.flexible(), spacing: Space.m), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xxxl) {
                    question("Who are you cooking for?", columns: three) {
                        ForEach(1...6, id: \.self) { n in
                            tile(n == 6 ? "6+" : "\(n)", on: n == 6 ? p.people >= 6 : p.people == n, big: true,
                                 spoken: n == 1 ? "Just me" : n == 6 ? "6 or more people" : "\(n) people") { p.people = n }
                        }
                    }
                    question("Any kids, picky eaters or allergies?", columns: columns) {
                        tile("Kids", symbol: "figure.and.child.holdinghands", on: has("kids")) { toggleTable("kids") }
                        tile("Picky eaters", symbol: "fork.knife", on: has("picky")) { toggleTable("picky") }
                        tile("Allergies", symbol: "allergens", on: has("allergies")) { toggleTable("allergies") }
                        tile("None of these", on: (p.table ?? []).isEmpty) { p.table = []; p.allergies = [] }
                    }
                    if has("allergies") {
                        question("Which allergies?", columns: columns) {
                            ForEach(Allergies.common.map(\.id) + extraAllergies, id: \.self) { id in
                                tile(Allergies.name(id), on: p.allergies?.contains(id) ?? false) { toggleAllergy(id) }
                            }
                        }
                        HStack(spacing: Space.m) {
                            TextField("Something else, like kiwi", text: $typed).onSubmit(addTyped)
                                .padding(.horizontal, Space.l).frame(minHeight: 44)
                                .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).fill(Color.hearthCard))
                            Button("Add", action: addTyped).buttonStyle(.hearthSecondary)
                                .disabled(typed.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                    question("Do you follow a diet?", columns: columns) {
                        tile("None", symbol: Diets.noneSymbol, on: p.diet == nil) { p.diet = nil }
                        ForEach(Diets.all, id: \.id) { d in tile(d.name, symbol: d.symbol, on: p.diet == d.id) { p.diet = d.id } }
                    }
                    question("Which meals should I plan?", columns: columns) {
                        ForEach(Slot.allCases, id: \.self) { s in
                            tile(s.rawValue, symbol: s.symbol, on: p.meals.contains(s)) {
                                if p.meals.contains(s) { if p.meals.count > 1 { p.meals.removeAll { $0 == s } } }
                                else { p.meals = Slot.allCases.filter { p.meals.contains($0) || $0 == s } }
                            }
                        }
                    }
                    question("Which days are busy?", columns: Array(repeating: GridItem(.flexible(), spacing: Space.s), count: 4)) {
                        ForEach(0..<7, id: \.self) { d in
                            tile(Days.short[d], on: p.busyDays.contains(d), spoken: Days.names[d]) {
                                if p.busyDays.contains(d) { p.busyDays.removeAll { $0 == d } } else { p.busyDays.append(d) }
                            }
                        }
                    }
                    question("How long can you cook on a busy night?", columns: columns) {
                        ForEach([15, 20, 30, 45], id: \.self) { m in tile("\(m) min", on: p.busyMinutes == m) { p.busyMinutes = m } }
                    }
                    VStack(alignment: .leading, spacing: Space.m) {
                        question("What's your weekly grocery budget?", columns: three) {
                            ForEach(GroceryBudgetField.presets, id: \.self) { amount in
                                tile("$\(amount)", on: p.budget == amount && customBudget.isEmpty, big: true) {
                                    budgetFocused = false
                                    p.budget = amount
                                    customBudget = ""
                                }
                            }
                        }
                        GroceryBudgetField(amount: $customBudget, focus: $budgetFocused)
                        if answersToSave == nil {
                            Text("Enter a weekly budget from $1 to $2,000.")
                                .font(.hearthCaption).foregroundStyle(Color.hearthBusy)
                        }
                        Text("Stores never ring up exactly on budget, so I'll aim for it and tell you if a week comes in a little over or under.")
                            .font(.hearthCaption).foregroundStyle(Color.hearthInk)
                    }
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.top, Space.s).padding(.bottom, Space.xxl)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.hearthBackground)
            .navigationTitle("Your answers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.tint(Color.hearthInk) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let answersToSave else { return }
                        store.changeAnswers(answersToSave)
                        dismiss()
                    }
                    .fontWeight(.semibold).tint(Color.hearthInk)
                    .disabled(answersToSave == nil || answersToSave == store.profile)
                }
            }
        }
    }

    private func question<Tiles: View>(_ title: String, columns: [GridItem], @ViewBuilder tiles: () -> Tiles) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text(title).font(.hearthTitle).foregroundStyle(Color.hearthInk).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, spacing: Space.m) { tiles() }
        }
    }

    /// A quiz answer: a big tile, filled indigo when picked
    private func tile(_ title: String, symbol: String? = nil, on: Bool, big: Bool = false, spoken: String? = nil, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { action() } } label: {
            VStack(spacing: Space.s) {
                if let symbol { Image(systemName: symbol).font(.system(size: 22, weight: .semibold)) }
                Text(title).font(big ? .hearthNumber : .hearthHeadline).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: symbol == nil ? 56 : 84, maxHeight: .infinity) // a row of tiles shares one height
            .padding(.horizontal, Space.s)
            .foregroundStyle(on ? Color.hearthOnAction : Color.hearthInk)
            .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).fill(on ? Color.hearthAction : Color.hearthCard))
            .softShadow(on ? 0.4 : 0.6)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityLabel(spoken ?? title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func has(_ key: String) -> Bool { p.table?.contains(key) ?? false }
    private var extraAllergies: [String] { (p.allergies ?? []).filter { id in !Allergies.common.contains { $0.id == id } } }

    private func toggleTable(_ key: String) {
        var t = p.table ?? []
        if t.contains(key) { t.removeAll { $0 == key } } else { t.append(key) }
        p.table = t
        if key == "allergies" && !t.contains("allergies") { p.allergies = [] }
    }
    private func toggleAllergy(_ id: String) {
        var a = p.allergies ?? []
        if a.contains(id) { a.removeAll { $0 == id } } else { a.append(id) }
        p.allergies = a
    }
    private func addTyped() {
        for id in Allergies.parse(typed) where !(p.allergies ?? []).contains(id) { p.allergies = (p.allergies ?? []) + [id] }
        typed = ""
    }
}
