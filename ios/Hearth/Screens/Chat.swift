import SwiftUI

/// Talking to Grandma. Replies can carry action cards that change the plan, list or household.
struct ChatScreen: View {
    @Environment(AppStore.self) private var store
    @State private var text = ""
    @State private var thinking = false
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: Space.l) {
                            ForEach(store.data.messages) { m in
                                ChatBubble(text: m.text, fromGrandma: m.from == .agent)
                                ForEach(Array(m.cards.enumerated()), id: \.offset) { i, card in
                                    ActionCard(card: card, messageId: m.id, index: i).padding(.leading, ChatBubble.avatar + Space.s)
                                }
                            }
                            if thinking { ThinkingDots().padding(.leading, ChatBubble.avatar + Space.s) }
                            Color.clear.frame(height: 1).id("end")
                        }
                        .padding(Metrics.gutter)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: store.data.messages.count) { withAnimation { proxy.scrollTo("end") } }
                    .onChange(of: thinking) { withAnimation { proxy.scrollTo("end") } }
                    .onAppear { proxy.scrollTo("end") }
                }
                suggestionRow
                inputBar
            }
            .background(Color.hearthBackground)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: Space.s) {
                        GrandmaView().frame(width: 28)
                        Text("Grandma").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.hearthBackground, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .recipeDestinations()
        }
        .onAppear {
            if !store.chatDraft.isEmpty { text = store.chatDraft; focused = true }
            // Debug builds: `-ask "Something quick"` sends a message on open (for testing the Worker)
            if let q = DebugLaunch.value("ask"), !store.data.messages.contains(where: { $0.text == q }) { send(q) }
        }
    }

    private var suggestionRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                ForEach(GrandmaRules.suggestions, id: \.self) { q in
                    Button(q) { send(q) }
                        .font(.hearthCaption)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(Color.hearthCard).overlay(Capsule().strokeBorder(Color.hearthLine)))
                        .foregroundStyle(Color.hearthInk)
                        .disabled(thinking)
                }
            }
            .padding(.horizontal, Metrics.gutter)
        }
        .padding(.vertical, Space.s)
    }

    private var inputBar: some View {
        HStack(spacing: Space.m) {
            TextField("Ask Grandma", text: $text, axis: .vertical)
                .lineLimit(1...4)
                .focused($focused)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(Capsule().fill(Color.hearthCard).overlay(Capsule().strokeBorder(Color.hearthLine)))
                .onSubmit { send(text) }
            Button { send(text) } label: {
                Image(systemName: "arrow.up").font(.system(size: 17, weight: .bold))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.hearthAction))
                    .foregroundStyle(Color.hearthOnAction)
            }
            .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty || thinking)
            .accessibilityLabel("Send")
        }
        .foregroundStyle(Color.hearthInk)
        .padding(.horizontal, Metrics.gutter).padding(.bottom, Space.m)
    }

    private func send(_ value: String) {
        let q = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, !thinking, let profile = store.profile else { return }
        store.push(Message(from: .you, text: q))
        text = ""
        store.chatDraft = ""
        thinking = true
        Task {
            defer { thinking = false }
            do {
                // The model, through the Hearth Worker
                let reply = try await GrandmaAgent.ask(history: store.data.messages, store: store)
                if let change = reply.learned { store.updateProfile(change) }
                store.push(reply.message)
            } catch {
                // Offline or the server is down: the rule-based Grandma, which still learns simple preferences
                if let learned = GrandmaRules.learn(q, profile) {
                    if let change = learned.learned { store.updateProfile(change) }
                    store.push(learned.message)
                } else {
                    store.push(GrandmaRules.respond(q, store))
                }
            }
        }
    }
}

/// An action under one of Grandma's messages
struct ActionCard: View {
    @Environment(AppStore.self) private var store
    let card: Card
    let messageId: UUID
    let index: Int

    var body: some View {
        switch card {
        case let .recipe(id, week, day, slot, note):
            recipeCard(id, RecipeRoute(recipeId: id, week: week, day: day, slot: slot), note: note) { EmptyView() }
        case let .swap(id, week, day, slot, note, done):
            recipeCard(id, RecipeRoute(recipeId: id, week: week, day: day, slot: slot), note: note ?? "\(Days.label(week, day)) \(slot.rawValue.lowercased())") {
                Button(done ? "Swapped in" : "Swap in") {
                    store.setMeal(week, day, slot, id)
                    store.markCardDone(messageId, index)
                }
                .buttonStyle(HearthButtonStyle(kind: done ? .secondary : .primary, fullWidth: true))
                .disabled(done)
            }
        case let .approveWeek(done):
            let approved = done || store.data.nextApproved
            Button(approved ? "Next week approved" : "Approve next week") {
                store.approveNext()
                store.markCardDone(messageId, index)
            }
            .buttonStyle(HearthButtonStyle(kind: approved ? .secondary : .primary))
            .disabled(approved)
            .sensoryFeedback(.success, trigger: approved)
        case let .listAdd(items, done):
            Button(done ? "Added to your list" : "Add \(items.count) to list") {
                store.addToList(items)
                store.markCardDone(messageId, index)
            }
            .buttonStyle(HearthButtonStyle(kind: done ? .secondary : .primary))
            .disabled(done)
            .sensoryFeedback(.success, trigger: done)
        case let .learned(facts):
            VStack(alignment: .leading, spacing: Space.s) {
                Label("SAVED TO YOUR HOUSEHOLD", systemImage: "sparkles").font(.hearthData)
                ForEach(facts, id: \.self) { Text($0).font(.hearthBody) }
            }
            .foregroundStyle(Color.hearthInk)
            .padding(Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous).fill(Color.mintTint))
        }
    }

    private func recipeCard<Extra: View>(_ id: String, _ route: RecipeRoute, note: String?, @ViewBuilder extra: () -> Extra) -> some View {
        CardSurface(padding: 14) {
            VStack(alignment: .leading, spacing: Space.m) {
                if let r = Catalog.recipe(id) {
                    NavigationLink(value: route) { MealRow(recipe: r, photo: store.photo(for: id)) }.buttonStyle(.plain)
                }
                if let note { Text(note).font(.hearthCaption).foregroundStyle(Color.hearthInk) }
                extra()
            }
        }
    }
}

/// Grandma is typing
struct ThinkingDots: View {
    @State private var on = false
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3) { i in
                Circle().fill(Palette.indigo).frame(width: 8, height: 8)
                    .opacity(on ? 1 : 0.25)
                    .animation(.easeInOut(duration: 0.5).repeatForever().delay(Double(i) * 0.15), value: on)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(Capsule().fill(Color.blush))
        .onAppear { on = true }
        .accessibilityLabel("Grandma is thinking")
    }
}
