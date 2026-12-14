import Foundation

/// Grandma without the model (web: src/lib/agent.ts). Understands a handful of requests and answers with
/// the same action cards, built from the same planning logic, so the chat works offline too.
@MainActor
enum GrandmaRules {
    static let suggestions = [
        "What's for dinner tonight?", "Swap Thursday dinner", "Use up the spinach", "Something quick",
        "What do I still need to buy?", "Approve next week", "I love lemon and pasta", "No mushrooms, please",
    ]

    private static func has(_ t: String, _ pattern: String) -> Bool { t.range(of: pattern, options: .regularExpression) != nil }

    /// Finds "thursday", "thu", "tomorrow", "tonight", "next friday"
    private static func findDay(_ t: String) -> (Week, Int)? {
        let today = Days.today
        if has(t, #"\b(today|tonight)\b"#) { return (.this, today) }
        if has(t, #"\btomorrow\b"#) { return today == 6 ? (.next, 0) : (.this, today + 1) }
        guard let i = Days.names.firstIndex(where: { d in
            let n = d.lowercased(); return has(t, "\\b\(n.prefix(3))(\(n.dropFirst(3)))?\\b")
        }) else { return nil }
        return (has(t, #"\bnext\b"#) || i < today ? .next : .this, i)
    }

    private static func findSlot(_ t: String) -> Slot {
        has(t, "breakfast|morning") ? .breakfast : has(t, "lunch") ? .lunch : .dinner
    }

    private static func when(_ w: Week, _ d: Int) -> String {
        w == .this && d == Days.today ? "today" : "\(w == .next ? "next " : "on ")\(Days.names[d])"
    }

    /// Picks up simple facts: "I love lemon and pasta", "no mushrooms", "20 minutes on weeknights", "budget is $80"
    static func learn(_ input: String, _ p: Profile) -> GrandmaAgent.Reply? {
        let t = input.lowercased()
        let word = { (k: String) in has(t, "\\b\(k.replacingOccurrences(of: "-", with: "[ -]"))s?\\b") }
        let negative = has(t, #"\b(no|don'?t|do not|hate|avoid|allergic|can'?t|never|not a fan)\b"#)
        let positive = has(t, #"\b(love|like|enjoy|fan of|favou?rite|into)\b"#)
        let likes = positive && !negative ? Catalog.tasteOptions.filter(word) : []
        let avoid = negative ? Catalog.avoidOptions.filter(word) : []
        let minutes = t.firstMatch(#"(\d{2})\s*min"#).flatMap(Int.init)
        let budget = t.firstMatch(#"\$\s?(\d{2,3})"#).flatMap(Int.init)
        var facts: [String] = []
        facts += likes.map { "Likes \($0.replacingOccurrences(of: "-", with: " "))" }
        facts += avoid.map { "Avoids \($0.replacingOccurrences(of: "-", with: " "))" }
        let setsMinutes = minutes != nil && has(t, "busy|weeknight|night|time|cook")
        let setsBudget = budget != nil && has(t, "budget|spend|week")
        if setsMinutes { facts.append("Busy nights: \(minutes!) minutes at most") }
        if setsBudget { facts.append("Budget $\(budget!) a week") }
        guard !facts.isEmpty else { return nil }
        let next = p.likes.isEmpty && likes.isEmpty ? "What do you love to eat?"
            : p.avoid.isEmpty && avoid.isEmpty ? "Anything you avoid or are allergic to?"
            : !setsMinutes && p.busyMinutes == 30 ? "How many minutes can you cook on a busy weeknight?"
            : "I've redrafted next week with that in mind."
        return GrandmaAgent.Reply(message: Message(from: .agent, text: "Got it. \(next)", cards: [.learned(facts: facts)]), learned: { p in
            for l in likes where !p.likes.contains(l) { p.likes.append(l) }
            for a in avoid where !p.avoid.contains(a) { p.avoid.append(a) }
            if setsMinutes { p.busyMinutes = minutes! }
            if setsBudget { p.budget = budget! }
        })
    }

    static func respond(_ input: String, _ store: AppStore) -> Message {
        guard let planner = store.planner else { return Message(from: .agent, text: "Let's finish setting up first.") }
        let t = input.lowercased()
        let today = Days.today
        let say = { (text: String, cards: [Card]) in Message(from: .agent, text: text, cards: cards) }

        if has(t, "approve|looks good|sign off") {
            if store.data.nextApproved { return say("Next week is already approved. Your list and coupons are ready.", []) }
            let g = planner.weekGroceries(store.plan(.next))
            let dinners = store.plan(.next).filter { $0.contains { $0.slot == .dinner } }.count
            return say("Next week has \(dinners) dinners and about \(money(g.cost)) of groceries after \(money(g.saved)) in deals. Approve it?", [.approveWeek(done: false)])
        }

        if has(t, "swap|instead|something else|change|replace|don'?t want|not feeling") {
            let (w, d) = findDay(t) ?? (.this, today)
            let slot = findSlot(t)
            if !Days.isEditable(w, d) { return say("\(Days.names[d]) has already happened, so there's nothing to swap.", []) }
            let meals = store.plan(w)[d]
            let current = meals.first { $0.slot == slot }.flatMap { Catalog.recipe($0.recipeId) }
            let alts = planner.alternatives(w, d, slot, meals: meals)
            return say("\(current.map { "Instead of \($0.name.lowercased())" } ?? "For \(slot.rawValue.lowercased())") \(when(w, d)), here are my best options:",
                       alts.map { .swap(recipeId: $0.recipe.id, week: w, day: d, slot: slot, note: $0.reasons.first?.text, done: false) })
        }

        if let what = t.firstMatch(#"add (.+?) to (?:my |the )?(?:grocery |shopping )?list"#) {
            let items = what.components(separatedBy: CharacterSet(charactersIn: ",")).flatMap { $0.components(separatedBy: " and ") }
                .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            return say("Add \(andList(items)) to your list?", [.listAdd(items: items, done: false)])
        }

        let mentioned = store.data.pantry.first { p in
            t.contains(p.key.replacingOccurrences(of: "-", with: " ")) || t.contains(p.name.lowercased()) || t.contains(String(p.name.lowercased().dropLast(p.name.hasSuffix("s") ? 1 : 0)))
        }
        if mentioned != nil || has(t, "expir|use (it )?up|going off|use soon|spoil") {
            let keys = mentioned.map { [$0.key] } ?? store.useSoon.map(\.key)
            let what = mentioned?.name.lowercased() ?? andList(store.useSoon.map { $0.name.lowercased() })
            let matches = Catalog.recipes.filter { r in !planner.avoided(r) && r.ingredients.contains { keys.contains($0.key) } }
                .sorted { planner.coverage($0).missing.count < planner.coverage($1).missing.count }.prefix(3)
            if matches.isEmpty { return say("I don't have a recipe that uses \(what) yet.", []) }
            return say("These use \(what), fewest missing ingredients first:", matches.map { r in
                let n = planner.coverage(r).missing.count
                return .recipe(recipeId: r.id, week: .this, day: today, slot: nil, note: n > 0 ? "\(n) missing" : "Everything is at home")
            })
        }

        if has(t, "quick|fast|busy|tired|easy|lazy") {
            let quick = Catalog.recipes.filter { $0.minutes <= 20 && !$0.tags.contains("breakfast") && !planner.avoided($0) }
                .sorted { (planner.coverage($0).missing.count, $0.minutes) < (planner.coverage($1).missing.count, $1.minutes) }.prefix(3)
            return say("Here are the quickest meals you can make with what you have:",
                       quick.map { .recipe(recipeId: $0.id, week: .this, day: today, slot: nil, note: "\($0.minutes) minutes") })
        }

        if has(t, "missing|grocer|shopping|buy|list") {
            let g = planner.weekGroceries(store.plan(.this), fromDay: today)
            if g.items.isEmpty { return say("You have everything for the rest of this week.", []) }
            return say("For the rest of this week you still need \(andList(g.items.map { $0.name.lowercased() })). That's about \(money(g.cost)), with \(money(g.saved)) off from deals.",
                       [.listAdd(items: g.items.map(\.name), done: false)])
        }

        let at = findDay(t)
        if at != nil || has(t, "dinner|lunch|breakfast|eat|cook|plan") {
            let (w, d) = at ?? (.this, today)
            let asked: Slot? = has(t, "breakfast|morning|lunch|dinner|tonight|supper") ? findSlot(t) : nil
            let meals = store.plan(w)[d].filter { asked == nil || $0.slot == asked }
            let what = asked?.rawValue.lowercased() ?? "the plan"
            if meals.isEmpty { return say("There's no \(what) planned \(when(w, d)) yet. Ask me to suggest something.", []) }
            return say("Here's \(what) \(when(w, d)):", meals.map { .recipe(recipeId: $0.recipeId, week: w, day: d, slot: $0.slot, note: $0.slot.rawValue) })
        }

        return say("I can swap a meal, find something quick, use up what's about to spoil, check what you still need to buy, or approve next week.", [])
    }
}

extension String {
    /// The first capture group of a regular expression, if it matches
    func firstMatch(_ pattern: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: self, range: NSRange(startIndex..., in: self)), m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: self) else { return nil }
        return String(self[r])
    }
}
