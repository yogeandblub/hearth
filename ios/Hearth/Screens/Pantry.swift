import SwiftUI

/// The digital pantry: what's at home, soonest to spoil first, plus this week's deals
struct PantryScreen: View {
    @Environment(AppStore.self) private var store
    @State private var filter = Filter.all
    @State private var adding = false

    enum Filter: String, CaseIterable { case all = "Everything", soon = "Use soon" }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Show", selection: $filter.animation(.snappy)) {
                        ForEach(Filter.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    ForEach(items) { item in
                        row(item)
                            .swipeActions {
                                Button("Used up", systemImage: "checkmark") { withAnimation { store.usedUp(item) } }.tint(Palette.mint)
                            }
                            .swipeActions(edge: .leading) {
                                Button("Cook with it", systemImage: "frying.pan") { store.openChat("Use up the \(item.name.lowercased())") }.tint(Palette.indigo)
                            }
                    }
                } footer: {
                    Text("Swipe left when something's used up, right to ask Grandma what to cook with it.")
                        .font(.hearthCaption).foregroundStyle(Color.hearthInk)
                }
                .listRowBackground(Color.hearthCard)

                Section {
                    ForEach(Catalog.deals, id: \.key) { deal in dealRow(deal) }
                } header: {
                    Text("Deals this week").font(.hearthHeadline).foregroundStyle(Color.hearthInk).textCase(nil)
                }
                .listRowBackground(Color.hearthCard)
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.horizontal, Space.xl, for: .scrollContent)
            .listSectionSpacing(Space.xxl)
            .contentMargins(.bottom, 100, for: .scrollContent)
            .background(Color.hearthBackground)
            .navigationTitle("Pantry")
            .toolbar {
                Button { adding = true } label: { Image(systemName: "plus") }
                    .tint(Color.hearthInk)
                    .accessibilityLabel("Add to pantry")
            }
            .sheet(isPresented: $adding) { AddPantryItem().presentationDetents([.height(340)]) }
        }
    }

    private var items: [PantryItem] {
        store.data.pantry
            .filter { filter == .all || $0.useSoon }
            .sorted { ($0.daysLeft ?? 99, $0.name) < ($1.daysLeft ?? 99, $1.name) }
    }

    private func row(_ item: PantryItem) -> some View {
        let uses = Catalog.recipes.filter { $0.ingredients.contains { $0.key == item.key } }.count
        return HStack {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(item.name).font(.hearthBody.weight(.semibold)).foregroundStyle(Color.hearthInk)
                Text(uses > 0 ? "In \(uses) recipe\(uses > 1 ? "s" : "")" : "Staple").font(.hearthCaption).foregroundStyle(Color.hearthInk)
            }
            Spacer()
            if let d = item.daysLeft {
                Chip(text: expiryText(d), kind: d <= 3 ? .useSoon : .neutral, symbol: d <= 3 ? "hourglass" : "calendar")
            }
        }
        .padding(.vertical, Space.xs)
    }

    private func dealRow(_ deal: Deal) -> some View {
        let on = store.data.clipped.contains(deal.key)
        return HStack {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(deal.key.replacingOccurrences(of: "-", with: " ").capitalized).font(.hearthBody.weight(.semibold))
                Text("\(deal.save) at \(deal.store)\(Catalog.prices[deal.key].map { ", usually \(money($0))" } ?? "")")
                    .font(.hearthCaption)
            }
            .foregroundStyle(Color.hearthInk)
            Spacer()
            Button(on ? "Clipped" : "Clip") { store.clip(deal.key) }
                .buttonStyle(HearthButtonStyle(kind: on ? .quiet : .secondary))
                .disabled(on)
                .sensoryFeedback(.success, trigger: on)
        }
    }
}

/// Add something to the pantry, with how long it keeps
struct AddPantryItem: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var tracksExpiry = true
    @State private var days = 5
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text("Add to pantry").font(.hearthTitle)
            TextField("What is it? Spinach, milk, salmon…", text: $name)
                .focused($focused)
                .padding(Space.m)
                .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).fill(Color.hearthCard))
                .overlay(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).strokeBorder(Color.hearthLine))
            Toggle("Goes off", isOn: $tracksExpiry.animation())
            if tracksExpiry {
                Stepper(value: $days, in: 0...60) {
                    Text(expiryText(days).uppercased()).font(.hearthData)
                }
            }
            Button("Add") {
                store.addPantryItem(name: name, daysLeft: tracksExpiry ? days : nil)
                dismiss()
            }
            .buttonStyle(.hearth(.primary, fullWidth: true))
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .foregroundStyle(Color.hearthInk)
        .tint(Palette.indigo)
        .padding(Metrics.gutter)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color.hearthBackground)
        .onAppear { focused = true }
    }
}
