import SwiftUI

/// Talking to Grandma. Replies can carry action cards that change the plan, list or household.
struct ChatScreen: View {
    @Environment(AppStore.self) private var store
    @State private var text = ""
    @State private var thinking = false
    @State private var voice = VoiceInput()
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Our own header rather than the system bar: on iOS 26 the bar takes on the colour of
                // whatever scrolls beneath it, and a column of indigo bubbles turned it navy
                HStack(spacing: Space.s) {
                    GrandmaView().frame(width: 28)
                    Text("Grandma").font(.hearthHeadline).foregroundStyle(Color.hearthInk)
                }
                .frame(maxWidth: .infinity).padding(.top, Space.l).padding(.bottom, Space.l)
                .background(Color.hearthBackground)
                .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: Space.l) {
                            // A fresh chat opens with a hello that isn't saved
                            if store.data.messages.isEmpty { ChatBubble(text: GrandmaRules.hello(for: store.data.chatContext)) }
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
                // Answers to whatever Grandma just said; hidden while she thinks or you're talking
                if !replyChips.isEmpty && !thinking && !voice.isListening { suggestionRow.transition(.opacity) }
                if voice.status == .denied || voice.status == .unavailable { voiceProblem }
                inputBar
            }
            .background(Color.hearthBackground)
            .toolbar(.hidden, for: .navigationBar)
            .recipeDestinations()
        }
        .onChange(of: voice.transcript) { _, said in if voice.isListening || !said.isEmpty { text = said } }
        .onDisappear { voice.stop() }
        .onAppear {
            if !store.chatDraft.isEmpty { text = store.chatDraft; focused = true }
            // Debug builds: `-ask "Something quick"` sends a message on open (for testing the Worker)
            if let q = DebugLaunch.value("ask"), !store.data.messages.contains(where: { $0.text == q }) { send(q) }
        }
    }

    private var suggestionRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                ForEach(replyChips, id: \.self) { q in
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

    /**
     * The chips always answer Grandma's last message: her hello gets the starters; after that, the replies
     * she suggested with her answer, or (offline, or if she didn't) ones read from what she said.
     */
    private var replyChips: [String] {
        guard let last = store.data.messages.last else { return GrandmaRules.starters(for: store.data.chatContext) }
        guard last.from == .agent else { return [] }
        return last.replies ?? GrandmaRules.replies(to: last.text)
    }

    private var voiceProblem: some View {
        Text(voice.status == .denied
             ? "To talk to Grandma, allow the microphone and speech recognition for Hearth in Settings."
             : "Voice isn't available right now. You can still type.")
            .font(.hearthCaption).foregroundStyle(Color.hearthInk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.gutter).padding(.bottom, Space.s)
    }

    private var inputBar: some View {
        // A rounded rectangle, not a capsule: one line looks like a pill, and longer messages keep
        // clear of the corners as the field grows. The send button stays at the bottom edge.
        let field = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return HStack(alignment: .bottom, spacing: Space.m) {
            TextField(voice.isListening ? "Listening…" : "Ask Grandma", text: $text, axis: .vertical)
                .lineLimit(1...6)
                .focused($focused)
                .padding(.horizontal, Space.l + 2).padding(.vertical, Space.m)
                .frame(minHeight: 44)
                .background(field.fill(Color.hearthCard).overlay(field.strokeBorder(Color.hearthLine)))
                .onSubmit { send(text) }
            actionButton
        }
        .foregroundStyle(Color.hearthInk)
        .padding(.horizontal, Metrics.gutter).padding(.bottom, Space.m)
    }

    /// One button beside the field: the mic while it's empty, stop while listening, send once there's text
    @ViewBuilder private var actionButton: some View {
        let empty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if voice.isListening {
            circle("stop.fill", fill: Color.hearthAction, ink: Color.hearthOnAction) { voice.stop() }
                .accessibilityLabel("Stop listening")
                .overlay(Circle().stroke(Color.hearthAction.opacity(0.3), lineWidth: 6).scaleEffect(1.15))
                .sensoryFeedback(.start, trigger: voice.isListening)
        } else if empty {
            circle("mic.fill", fill: Color.lilac, ink: Color.hearthInk) {
                focused = false
                Task { await voice.start(after: text) }
            }
            .accessibilityLabel("Talk to Grandma")
            .disabled(thinking)
        } else {
            circle("arrow.up", fill: Color.hearthAction, ink: Color.hearthOnAction) { send(text) }
                .accessibilityLabel("Send")
                .disabled(thinking)
        }
    }

    private func circle(_ symbol: String, fill: Color, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 17, weight: .bold))
                .frame(width: 44, height: 44)
                .background(Circle().fill(fill))
                .foregroundStyle(ink)
        }
    }

    /// Saves what Grandma learned, and gives her "saved to your household" card the means to undo it
    private func applying(_ reply: GrandmaAgent.Reply) -> Message {
        guard let change = reply.learned, let undo = store.updateProfile(change) else { return reply.message }
        var message = reply.message
        // The card lists what really changed (not what the model said it saved); nothing new, no card
        message.cards = message.cards.compactMap { card in
            if case .learned = card { return undo.isEmpty ? nil : .saved(facts: undo.facts, undo: undo, undone: false) }
            return card
        }
        if !undo.isEmpty && !message.cards.contains(where: { if case .saved = $0 { true } else { false } }) {
            message.cards.append(.saved(facts: undo.facts, undo: undo, undone: false))
        }
        return message
    }

    private func send(_ value: String) {
        let q = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, !thinking, let profile = store.profile else { return }
        voice.stop()
        voice.clear()
        store.push(Message(from: .you, text: q))
        text = ""
        store.chatDraft = ""
        thinking = true
        Task {
            defer { thinking = false }
            do {
                // The model, through the Hearth Worker
                let reply = try await GrandmaAgent.ask(history: store.data.messages, store: store)
                store.push(applying(reply))
            } catch {
                // Offline or the server is down: the rule-based Grandma, which still learns simple preferences
                if let learned = GrandmaRules.learn(q, profile) {
                    store.push(applying(learned))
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
    @State private var pickingStores = false

    var body: some View {
        switch card {
        case let .findStores(done):
            let names = (store.data.stores ?? []).map(\.name)
            VStack(alignment: .leading, spacing: Space.s) {
                if done, !names.isEmpty {
                    Label("COUPONS FROM", systemImage: "storefront.fill").font(.hearthData)
                    Text(andList(names)).font(.hearthHeadline)
                }
                Button(done ? "Change stores" : "Find stores near me", systemImage: done ? "storefront" : "location.fill") { pickingStores = true }
                    .buttonStyle(HearthButtonStyle(kind: done ? .secondary : .primary))
            }
            .foregroundStyle(Color.hearthInk)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sheet(isPresented: $pickingStores) { StoresScreen() }
        case let .recipe(id, week, day, slot, note):
            recipeCard(id, RecipeRoute(recipeId: id, week: week, day: day, slot: slot), note: note) { EmptyView() }
        case let .swap(id, week, day, slot, note, done):
            recipeCard(id, RecipeRoute(recipeId: id, week: week, day: day, slot: slot), note: note ?? "\(Days.label(week, day)) \(slot.rawValue.lowercased())") {
                Button(done ? "Swapped in" : "Swap in") {
                    store.grandmaSwap(week, day, slot, id)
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
        case let .substituted(key, with, added, undone):
            let name = Catalog.ingredientName(key) ?? key
            VStack(alignment: .leading, spacing: Space.s) {
                Label(undone ? "PUT BACK ON YOUR LIST" : "YOUR LIST IS UPDATED", systemImage: undone ? "arrow.uturn.backward" : "checklist").font(.hearthData)
                Text(undone ? "Put \(name.lowercased()) back on your list." : "Took \(name.lowercased()) off your list. You're using \(with) instead\(added ? ", and it's on your list now" : "").")
                    .font(.hearthBody)
                if !undone {
                    UndoButton {
                        store.undoSubstitution(key)
                        store.markCardDone(messageId, index)
                    }
                }
            }
            .foregroundStyle(Color.hearthInk)
            .frame(maxWidth: .infinity, alignment: .leading)
        case let .learned(facts):
            savedCard(facts, undone: false, undo: nil)
        case let .saved(facts, undo, undone):
            savedCard(facts, undone: undone) {
                store.undoProfileChange(undo)
                store.markCardDone(messageId, index)
            }
        }
    }

    /// What Grandma saved about the household; Undo takes just this back
    private func savedCard(_ facts: [String], undone: Bool, undo: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Label(undone ? "NOT SAVED" : "SAVED TO YOUR HOUSEHOLD", systemImage: undone ? "arrow.uturn.backward" : "sparkles").font(.hearthData)
            ForEach(facts, id: \.self) { Text($0).font(.hearthBody).strikethrough(undone) }
            if let undo, !undone { UndoButton(action: undo) }
        }
        .foregroundStyle(Color.hearthInk)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func recipeCard<Extra: View>(_ id: String, _ route: RecipeRoute, note: String?, @ViewBuilder extra: () -> Extra) -> some View {
        CardSurface {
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
        .background(Capsule().fill(Color.hearthCard)).softShadow(0.4)
        .onAppear { on = true }
        .accessibilityLabel("Grandma is thinking")
    }
}


/// Undo under a chat card: the same size as the card's text, underlined so it reads as tappable
struct UndoButton: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text("Undo").font(.hearthBody.weight(.semibold)).underline().foregroundStyle(Color.hearthInk)
                .frame(minHeight: 44, alignment: .leading) // a full-size tap target around the short word
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
