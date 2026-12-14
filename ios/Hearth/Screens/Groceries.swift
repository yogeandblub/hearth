import SwiftUI

/// The grocery list, built from the plan: what the week still needs, coupons to clip, and your own items
struct ListScreen: View {
    @Environment(AppStore.self) private var store
    @State private var newItem = ""
    @FocusState private var adding: Bool

    var body: some View {
        NavigationStack {
            Group {
                if let list = store.groceries {
                    let inBasket = list.all.filter { store.data.checked.contains($0.name) }
                    List {
                        Section {
                            StatRow(stats: [("\(list.all.count - inBasket.count)", "to buy"), ("\(inBasket.count)", "in basket"),
                                            (money(list.cost), "total"), (money(list.saved), "saved")])
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())

                        ForEach(list.sections) { section in
                            Section {
                                ForEach(section.items) { item in
                                    row(item)
                                        .swipeActions {
                                            if section.id == "you" {
                                                Button("Remove", systemImage: "trash", role: .destructive) { store.removeFromList(item.name) }
                                            }
                                        }
                                }
                                if section.id == "you" { addRow }
                            } header: {
                                Text(section.title).font(.hearthHeadline).foregroundStyle(Color.hearthInk).textCase(nil)
                            } footer: {
                                if section.id == "you" && !store.data.nextApproved {
                                    Text("Next week's groceries join the list once you approve next week's plan.")
                                        .font(.hearthCaption).foregroundStyle(Color.hearthInk)
                                }
                            }
                            .listRowBackground(Color.hearthCard)
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .contentMargins(.horizontal, Space.xl, for: .scrollContent)
                    .listSectionSpacing(Space.xxl)
                    .contentMargins(.bottom, 100, for: .scrollContent)
                }
            }
            .background(Color.hearthBackground)
            .navigationTitle("List")
            .toolbar {
                if let list = store.groceries, !list.all.isEmpty {
                    ShareLink(item: list.all.map { "• \($0.name)" }.joined(separator: "\n"), subject: Text("Grocery list")) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .tint(Color.hearthInk)
                }
            }
        }
    }

    private func row(_ item: Planner.ListItem) -> some View {
        let on = store.data.checked.contains(item.name)
        let clipped = item.dealKey.map { store.data.clipped.contains($0) } ?? false
        return HStack(spacing: Space.m) {
            Button { withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { store.toggleChecked(item.name) } } label: {
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(on ? Palette.mint : Color.hearthInk)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(weight: .light), trigger: on)
            .accessibilityLabel("\(item.name), \(on ? "in the basket" : "not in the basket")")

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(item.name).font(.hearthBody.weight(.semibold)).strikethrough(on).foregroundStyle(Color.hearthInk)
                if !item.forMeals.isEmpty {
                    Text("For \(andList(item.forMeals.map { $0.lowercased() }))").font(.hearthCaption).foregroundStyle(Color.hearthInk).lineLimit(2)
                }
                if let deal = item.deal, let key = item.dealKey {
                    Button { store.clip(key) } label: {
                        Chip(text: clipped ? "Clipped" : "\(deal) at \(item.store ?? "store")", kind: clipped ? .atHome : .deal, symbol: clipped ? "checkmark" : "tag.fill")
                    }
                    .buttonStyle(.plain)
                    .disabled(clipped)
                    .sensoryFeedback(.success, trigger: clipped)
                }
            }
            Spacer()
            if let price = item.price { Text(money(price - item.save)).font(.hearthData).foregroundStyle(Color.hearthInk) }
        }
        .padding(.vertical, Space.xs)
        .opacity(on ? 0.6 : 1)
    }

    private var addRow: some View {
        HStack {
            TextField("Add an item, like coffee", text: $newItem)
                .focused($adding)
                .submitLabel(.done)
                .onSubmit(add)
            Button("Add", action: add).buttonStyle(.hearthQuiet).disabled(newItem.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .foregroundStyle(Color.hearthInk)
    }

    private func add() {
        let items = newItem.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if !items.isEmpty { withAnimation { store.addToList(items) } }
        newItem = ""
    }
}
