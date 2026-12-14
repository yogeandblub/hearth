import Foundation

/**
 * Grandma's side of the chat. `ask` calls the real model through the Hearth Worker, which holds the
 * OpenAI key (web: src/lib/llm.ts); the app never sees the key. If the Worker can't be reached,
 * `fallback` answers with simple rules (web: src/lib/agent.ts) so the chat always works.
 */
@MainActor
enum GrandmaAgent {
    static let endpoint = URL(string: "https://hearth.cdantonio-portfolio.workers.dev/api/chat")!

    struct Reply { let message: Message; let learned: ((inout Profile) -> Void)? }

    static let persona = """
    You are Grandma, the warm, practical kitchen agent inside Hearth, a meal-planning app. You plan the household's meals each week, keep the grocery list, track what's in the pantry and what's about to spoil, and find coupons. The household approves anything that changes the plan or spends money.

    Onboarding was kept short on purpose, so getting to know the household is your job. Early on, ask one easy question at a time (never a list of questions) about: what they love to eat, what they avoid or are allergic to, who is at the table (kids, picky eaters), how much time they have on weeknights, and their grocery budget. Weave questions into normal help rather than interrogating. Whenever they tell you something lasting about themselves, call update_profile right away.

    Keep replies short: one to three sentences, plain words, no emoji, no markdown. Only suggest recipes from the recipe book, by id. Always write a reply to the user, even when you call tools.
    """

    // MARK: The model

    static func ask(history: [Message], store: AppStore) async throws -> Reply {
        guard let planner = store.planner else { throw URLError(.cancelled) }
        var messages: [[String: Any]] = [["role": "system", "content": persona + "\n\n" + context(store, planner)]]
        messages += history.suffix(16).map { ["role": $0.from == .you ? "user" : "assistant", "content": $0.text] }

        var reply = try await post(["messages": messages, "tools": tools])
        let calls = reply["tool_calls"] as? [[String: Any]] ?? []
        var text = (reply["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        // Models sometimes answer with tool calls only. Report the calls back and ask for the reply to the user.
        if text.isEmpty && !calls.isEmpty {
            let results: [[String: Any]] = calls.map { c in
                let name = (c["function"] as? [String: Any])?["name"] as? String ?? ""
                return ["role": "tool", "tool_call_id": c["id"] as? String ?? "",
                        "content": name.hasPrefix("propose") || name == "suggest_recipes" ? "Shown to the user as cards they can tap." : "Saved."]
            }
            reply = try await post(["messages": messages + [["role": "assistant", "content": NSNull(), "tool_calls": calls]] + results])
            text = (reply["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }

        var cards: [Card] = []
        var learned: ((inout Profile) -> Void)?
        for c in calls {
            guard let f = c["function"] as? [String: Any], let name = f["name"] as? String else { continue }
            let a = (f["arguments"] as? String).flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] } ?? [:]
            switch name {
            case "update_profile":
                let (change, facts) = profileChange(a)
                learned = change
                if !facts.isEmpty { cards.append(.learned(facts: facts)) }
            case "suggest_recipes":
                for id in (a["recipe_ids"] as? [String] ?? []).filter({ Catalog.recipe($0) != nil }).prefix(3) {
                    cards.append(.recipe(recipeId: id, week: .this, day: Days.today, slot: nil, note: a["note"] as? String))
                }
            case "propose_swap":
                guard let w = (a["week"] as? String).flatMap(Week.init), let day = a["day"] as? Int,
                      let slot = (a["slot"] as? String).flatMap(Slot.init) else { break }
                for id in (a["recipe_ids"] as? [String] ?? []).filter({ Catalog.recipe($0) != nil }).prefix(3) {
                    cards.append(.swap(recipeId: id, week: w, day: day, slot: slot, note: nil, done: false))
                }
            case "propose_list_add":
                if let items = a["items"] as? [String], !items.isEmpty { cards.append(.listAdd(items: items, done: false)) }
            case "propose_approve_next_week":
                if !store.data.nextApproved { cards.append(.approveWeek(done: false)) }
            default: break
            }
        }
        if text.isEmpty { text = cards.isEmpty ? "Sorry, I lost my train of thought. Could you say that again?" : "Here you go." }
        return Reply(message: Message(from: .agent, text: text, cards: cards), learned: learned)
    }

    private static func post(_ body: [String: Any]) async throws -> [String: Any] {
        var req = URLRequest(url: endpoint, timeoutInterval: 30)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (bytes, res) = try await URLSession.shared.data(for: req)
        guard (res as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: bytes) as? [String: Any] else { throw URLError(.badServerResponse) }
        return json
    }

    /// Turns update_profile arguments into a change to the profile, plus plain-words facts for the "learned" card
    private static func profileChange(_ a: [String: Any]) -> ((inout Profile) -> Void, [String]) {
        let strs = { (k: String) in a[k] as? [String] ?? [] }
        let ints = { (k: String) in a[k] as? [Int] }
        let num = { (k: String) in (a[k] as? NSNumber)?.intValue }
        var facts = strs("add_likes").map { "Likes \($0.replacingOccurrences(of: "-", with: " "))" }
            + strs("add_avoid").map { "Avoids \($0.replacingOccurrences(of: "-", with: " "))" }
            + strs("loved_recipes").compactMap { Catalog.recipe($0).map { "Loves \($0.name.lowercased())" } }
        if let m = num("busy_minutes") { facts.append("Busy nights: \(m) minutes at most") }
        if let d = ints("busy_days") { facts.append("Busy on \(d.filter { (0..<7).contains($0) }.map { Days.names[$0] }.joined(separator: ", "))") }
        if let b = num("budget") { facts.append("Budget $\(b) a week") }
        if let p = num("people") { facts.append("Cooking for \(p)") }
        facts += strs("notes")
        let change: (inout Profile) -> Void = { p in
            func merge(_ base: [String], _ add: [String], _ remove: [String]) -> [String] {
                var out = base; for x in add where !out.contains(x) { out.append(x) }; return out.filter { !remove.contains($0) }
            }
            p.likes = merge(p.likes, strs("add_likes"), strs("remove_likes"))
            p.avoid = merge(p.avoid, strs("add_avoid"), strs("remove_avoid"))
            for id in strs("loved_recipes") { p.ratings[id] = 5 }
            p.notes = merge(p.notes, strs("notes"), [])
            if let m = num("busy_minutes") { p.busyMinutes = m }
            if let d = ints("busy_days") { p.busyDays = d }
            if let b = num("budget") { p.budget = b }
            if let n = num("people") { p.people = n }
        }
        return (change, facts)
    }

    /// What Grandma knows right now: the household, both weeks, what's spoiling, deals and the recipe book
    private static func context(_ store: AppStore, _ planner: Planner) -> String {
        let h = planner.household
        func week(_ w: Week) -> String {
            store.plan(w).enumerated().map { d, meals in
                "\(Days.names[d])\(h.busy[w, default: []].contains(d) ? " (busy)" : ""): " + (meals.isEmpty ? "nothing" : meals.map { "\($0.slot.rawValue) \($0.recipeId)" }.joined(separator: ", "))
            }.joined(separator: "\n")
        }
        let book = Catalog.recipes.map { r in
            "\(r.id): \(r.name), \(r.minutes) min, tags \(r.tags.joined(separator: "/")), missing \(planner.coverage(r).missing.map(\.ingredient.name).joined(separator: "/").ifEmpty("nothing"))"
        }.joined(separator: "\n")
        let soon = store.useSoon.map { "\($0.name) (\($0.daysLeft ?? 0) days)" }.joined(separator: ", ")
        let profileJSON = (try? JSONEncoder().encode(h.profile)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return """
        Today is \(Days.long(.now)) (day \(Days.today), 0 = Monday).

        Household: \(profileJSON)

        This week:
        \(week(.this))

        Next week (\(store.data.nextApproved ? "approved" : "draft, waiting for approval")):
        \(week(.next))

        Use soon: \(soon.ifEmpty("nothing"))
        Deals: \(Catalog.deals.map { "\($0.key) \($0.save) at \($0.store)" }.joined(separator: ", "))

        Recipe book:
        \(book)
        """
    }

    private static var tools: [[String: Any]] {
        let ids = Catalog.recipes.map(\.id)
        func fn(_ name: String, _ description: String, _ properties: [String: Any], _ required: [String] = []) -> [String: Any] {
            ["type": "function", "function": ["name": name, "description": description,
                                              "parameters": ["type": "object", "properties": properties, "required": required]]]
        }
        let strings: [String: Any] = ["type": "array", "items": ["type": "string"]]
        let recipeIds: [String: Any] = ["type": "array", "items": ["type": "string", "enum": ids]]
        return [
            fn("update_profile", "Save something lasting you learned about the household. Lists are merged with what is already known.", [
                "add_likes": ["type": "array", "items": ["type": "string", "enum": Catalog.tasteOptions]],
                "add_avoid": ["type": "array", "items": ["type": "string", "enum": Catalog.avoidOptions], "description": "Ingredients or styles never to plan"],
                "remove_likes": strings, "remove_avoid": strings,
                "loved_recipes": recipeIds,
                "busy_minutes": ["type": "number", "description": "Longest cook time on a busy night"],
                "busy_days": ["type": "array", "items": ["type": "integer", "minimum": 0, "maximum": 6], "description": "Busy weeknights every week, 0 = Monday. Replaces the current list."],
                "budget": ["type": "number", "description": "Weekly grocery budget in dollars"],
                "people": ["type": "integer"],
                "notes": ["type": "array", "items": ["type": "string"], "description": "Other lasting facts in a few words, e.g. \"cooks for a toddler\""],
            ]),
            fn("suggest_recipes", "Show recipe cards from the recipe book.", ["recipe_ids": recipeIds, "note": ["type": "string"]], ["recipe_ids"]),
            fn("propose_swap", "Offer replacements for one meal in the plan. The user picks one.", [
                "week": ["type": "string", "enum": ["this", "next"]],
                "day": ["type": "integer", "minimum": 0, "maximum": 6, "description": "0 = Monday"],
                "slot": ["type": "string", "enum": ["Breakfast", "Lunch", "Dinner"]],
                "recipe_ids": recipeIds,
            ], ["week", "day", "slot", "recipe_ids"]),
            fn("propose_list_add", "Offer to add items to the grocery list.", ["items": strings], ["items"]),
            fn("propose_approve_next_week", "Offer the button to approve next week's plan.", [:]),
        ]
    }
}

extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
