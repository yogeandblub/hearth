import Foundation

/**
 * Grandma's side of the chat. `ask` calls the real model through the Hearth Worker, which holds the
 * OpenAI key (web: src/lib/llm.ts); the app never sees the key. If the Worker can't be reached,
 * `fallback` answers with simple rules (web: src/lib/agent.ts) so the chat always works.
 */
@MainActor
enum GrandmaAgent {
    static let endpoint = URL(string: "https://hearth.cdantonio-portfolio.workers.dev/api/chat")!

    struct IngredientSwap {
        let ingredient: String
        let name: String
        let recipes: [String]
        let needToBuy: Bool
    }

    struct Reply {
        let message: Message
        let learned: ((inout Profile) -> Void)?
        var ingredientSwaps: [IngredientSwap] = []
    }

    static let persona = """
    You are Grandma, the warm, practical kitchen agent inside Kitchenfolk, a meal-planning app. You plan the household's meals each week, keep the grocery list, track what's in the pantry and what's about to spoil, and find coupons. The household approves anything that changes the plan or spends money.

    Onboarding was kept short on purpose, so getting to know the household is your job. Early on, ask one easy question at a time (never a list of questions) about: what they love to eat, what they avoid or are allergic to, who is at the table (kids, picky eaters; skip this if the household's `table` already says), allergies (the household's `allergies` are strict: never suggest a dish containing one, and they cover whole families, e.g. dairy means milk, cheese, yogurt and butter), how much time they have on weeknights, and their grocery budget. Weave questions into normal help rather than interrogating. Whenever they tell you something lasting about themselves, call update_profile right away.

    Keep replies short: one to three sentences, plain words, no emoji, no markdown. Only suggest recipes from the recipe book (tools take their ids), but in what you write always call a dish by its name ("black bean tacos with lime slaw"), never its id. Always write a reply to the user, even when you call tools.

    The household's answers (how many people, kids or picky eaters, allergies, diet, which meals, busy nights, weeknight minutes, budget) can all be changed through update_profile when they tell you. A diet (vegetarian, pescatarian, vegan) is strict like an allergy: set it with diet, don't list avoids for it. Saving changes the plan by itself: next week is redrafted at once (unless approved), and if the rest of this week no longer fits, Today asks them to OK a redraft. So after saving, say that next week is updated and, if this week is affected, that it's waiting for their OK on Today. Never offer to redo a week yourself.
    When they say they don't like or enjoy a food (and do not describe an allergy or a strict restriction), save it with update_profile.add_dislikes, not add_avoid. Dislikes are remembered separately from allergies and strict avoids, and future plans leave them out. After saving a new dislike, tell them that the plan has been updated and that you'll remember they don't like that food; if this week's plan needs approval, say so clearly.
    Busy days (busy_days) cover the whole day: on them breakfast and lunch take 10 minutes or are made ahead, and dinner fits their busy-night minutes or is a batch dish cooked at the weekend that only needs warming. Today reminds them what to prep: overnight oats the night before (they need 6 hours in the fridge), snacks that keep and batch dinners on Saturday or Sunday. When they ask when to prep, say that.
    You can see their calendar events with descriptions (under Calendar). Use them to make choices and say why, naming the event: if an event looks like eating out, check the plan before saying a meal is absent. If it's still planned, ask before changing it; for a potluck, suggest a dish to bring from the recipe book that they have most of, and offer to add what's missing; with guests coming, suggest a dish that feeds more and offer the swap; on a late or packed day, suggest a quicker or made-ahead meal. If an event's notes mention food (catered, a dish to bring, a dietary need), act on it. Never read their events back in full unless asked; mention only what matters for the food.
    Coupons come only from the stores they picked; with none picked there are no coupons, and the top of the List has Find stores.

    If the household's diet is "other", they follow a diet the app has no button for: ask what it is (one easy question) unless the notes already say, then save what it rules out with update_profile (avoid, and a short note such as "Halal: no pork or alcohol"). Coupons come from the stores they shop at (in the context); when they shop at several, say which store has the deal.

    Budget: groceries never land exactly on the budget. Plan close to it and, when it comes up, say plainly how far over or under the week is (the context gives the figures), keeping the gap small. If the recipe book has few dishes that fit the household, say so honestly rather than repeating one dish.

    Messages are often spoken aloud and transcribed, so they can be long, rambling, unpunctuated, and full of filler ("um", "so yeah") or self-corrections ("Tuesday, no, Wednesday"). Read the whole message before answering: the request may be at the end. When one message holds several things (a preference, a swap, something for the list), handle every one of them with the right tools, and take the last correction as the answer. In that case you may use up to five sentences.

    When the household settles on a substitute for an ingredient (they agree to one you offered, or say they have something to use instead), call substitute_ingredient straight away. It takes that ingredient off the grocery list for those meals. Set need_to_buy to false when they already have the substitute at home (e.g. "mine is already cooked", "I have chicken"), true when it must be bought, which puts it on the list. Then say in a few words what changed on the list.

    After every reply, call suggest_replies with two or three short things the user might say next, in their own voice (under six words each). They must fit what you just said: if you asked a question, each one is an answer to it ("20 minutes", "Half an hour"); if you offered something, a yes and a no ("Yes, please", "Not now"); otherwise, the natural next step. Never suggest something you can't do.
    """

    // MARK: The model

    static func ask(history: [Message], store: AppStore, requestID: UUID) async throws -> Reply {
        guard store.chatRequestID == requestID, let planner = store.planner else { throw URLError(.cancelled) }
        let system: [String: Any] = ["role": "system", "content": persona + "\n\n" + context(store, planner)]
        let messages = [system] + fitted(history, after: system)

        var reply = try await post(["messages": messages, "tools": tools])
        guard store.chatRequestID == requestID else { throw CancellationError() }
        var calls = reply["tool_calls"] as? [[String: Any]] ?? []
        var text = (reply["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        // Models sometimes answer with tool calls only. Report the calls back and ask for the reply to the user.
        if text.isEmpty && !calls.isEmpty {
            let results: [[String: Any]] = calls.map { c in
                let name = (c["function"] as? [String: Any])?["name"] as? String ?? ""
                let status = switch name {
                case "suggest_replies": "These are reply button suggestions."
                case "substitute_ingredient", "update_profile": "The app will check this request before applying it. Do not say it has already been applied."
                default: "The app will check whether this proposal can be shown as a card."
                }
                return ["role": "tool", "tool_call_id": c["id"] as? String ?? "", "content": status]
            }
            reply = try await post(["messages": messages + [["role": "assistant", "content": NSNull(), "tool_calls": calls]] + results])
            text = (reply["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            // The second pass may add its reply chips (or other calls) along with the text
            calls += reply["tool_calls"] as? [[String: Any]] ?? []
        }

        guard store.chatRequestID == requestID else { throw CancellationError() }
        return decode(calls: calls, text: text, nextApproved: store.data.nextApproved)
    }

    static func decode(calls: [[String: Any]], text replyText: String, nextApproved: Bool) -> Reply {
        var text = replyText
        var cards: [Card] = []
        var replies: [String]?
        var changes: [(inout Profile) -> Void] = []
        var swaps: [IngredientSwap] = []
        let offeredRecipes = Set(Catalog.recipes.map(\.id))
        for c in calls {
            guard let f = c["function"] as? [String: Any], let name = f["name"] as? String else { continue }
            let a = (f["arguments"] as? String).flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] } ?? [:]
            switch name {
            case "update_profile":
                changes.append(profileChange(a))
            case "suggest_recipes":
                for id in (a["recipe_ids"] as? [String] ?? []).filter(offeredRecipes.contains).prefix(3) {
                    cards.append(.recipe(recipeId: id, week: .this, day: Days.today, slot: nil, note: a["note"] as? String))
                }
            case "propose_swap":
                guard let w = (a["week"] as? String).flatMap(Week.init), let day = a["day"] as? Int, (0..<7).contains(day),
                      let slot = (a["slot"] as? String).flatMap(Slot.init) else { break }
                for id in (a["recipe_ids"] as? [String] ?? []).filter(offeredRecipes.contains).prefix(3) {
                    cards.append(.swap(recipeId: id, week: w, day: day, slot: slot, note: nil, done: false))
                }
            case "propose_list_add":
                if let items = a["items"] as? [String], !items.isEmpty { cards.append(.listAdd(items: items, done: false)) }
            case "propose_approve_next_week":
                if !nextApproved { cards.append(.approveWeek(done: false)) }
            case "suggest_replies":
                let r = (a["replies"] as? [String] ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty && $0.count <= 40 }
                if !r.isEmpty { replies = Array(r.prefix(3)) }
            case "substitute_ingredient":
                guard let key = a["ingredient"] as? String, Catalog.ingredientName(key) != nil,
                      let with = (a["substitute"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !with.isEmpty else { break }
                let buy = a["need_to_buy"] as? Bool ?? false
                let recipes = a["recipe_ids"] as? [String] ?? []
                swaps.append(IngredientSwap(ingredient: key, name: with, recipes: recipes, needToBuy: buy))
            default: break
            }
        }
        if text.isEmpty { text = cards.isEmpty && changes.isEmpty && swaps.isEmpty ? "Sorry, I lost my train of thought. Could you say that again?" : "Here you go." }
        // If she ends on a question about a known topic, the chips answer that question, whatever the model chose
        if let last = text.split(separator: "\n").last.map(String.init), let topic = GrandmaRules.topicReplies(to: lastSentence(last)) {
            replies = topic
        }
        let learned: ((inout Profile) -> Void)? = changes.isEmpty ? nil : { profile in
            for change in changes { change(&profile) }
        }
        return Reply(message: Message(from: .agent, text: text, cards: cards, replies: replies),
                     learned: learned, ingredientSwaps: swaps)
    }

    private static func lastSentence(_ text: String) -> String {
        let parts = text.split(whereSeparator: { ".!".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }
        return parts.last { !$0.isEmpty } ?? text
    }

    /// The Worker refuses bodies over 60,000 bytes. Spoken messages can be long, so rather than cut the
    /// newest message, older ones are dropped until it fits; the newest is always sent whole (up to a cap
    /// far beyond any real dictation).
    static let requestBudget = 52_000
    static let longestMessage = 20_000

    private static func fitted(_ history: [Message], after system: [String: Any]) -> [[String: Any]] {
        var turns = history.suffix(16).map { m -> [String: Any] in
            let text = m.text.count > longestMessage ? String(m.text.prefix(longestMessage)) : m.text
            return ["role": m.from == .you ? "user" : "assistant", "content": text]
        }
        func size(_ x: Any) -> Int { (try? JSONSerialization.data(withJSONObject: x))?.count ?? 0 }
        let fixed = size([system]) + size(["tools": tools])
        while turns.count > 1 && fixed + size(turns) > requestBudget { turns.removeFirst() }
        return turns
    }

    private static func post(_ body: [String: Any]) async throws -> [String: Any] {
        // Long spoken messages take the model longer to read and act on
        var req = URLRequest(url: endpoint, timeoutInterval: 60)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (bytes, res) = try await URLSession.shared.data(for: req)
        guard (res as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: bytes) as? [String: Any] else { throw URLError(.badServerResponse) }
        return json
    }

    /// Turns update_profile arguments into a change. The saved card describes the resulting profile diff.
    private static func profileChange(_ a: [String: Any]) -> (inout Profile) -> Void {
        let strs = { (k: String) in a[k] as? [String] ?? [] }
        let ints = { (k: String) in a[k] as? [Int] }
        let num = { (k: String) in (a[k] as? NSNumber)?.intValue }
        return { p in
            func merge(_ base: [String], _ add: [String], _ remove: [String]) -> [String] {
                var out = base; for x in add where !out.contains(x) { out.append(x) }; return out.filter { !remove.contains($0) }
            }
            p.likes = merge(p.likes, strs("add_likes"), strs("remove_likes"))
            p.avoid = merge(p.avoid, strs("add_avoid"), strs("remove_avoid"))
            let addDislikes = strs("add_dislikes"), removeDislikes = strs("remove_dislikes")
            if !addDislikes.isEmpty || !removeDislikes.isEmpty {
                p.dislikes = merge(p.dislikes ?? [], addDislikes, removeDislikes)
            }
            for id in strs("loved_recipes") { p.ratings[id] = 5 }
            p.notes = merge(p.notes, strs("notes"), [])
            if let m = num("busy_minutes") { p.busyMinutes = m }
            if let d = ints("busy_days") { p.busyDays = d.filter { (0..<7).contains($0) }.uniqued() }
            if let b = num("budget") { p.budget = b }
            if let n = num("people") { p.people = n }
            if let meals = a["meals"] as? [String] {
                let slots = Slot.allCases.filter { meals.contains($0.rawValue) }
                if !slots.isEmpty { p.meals = slots }
            }
            if let table = a["table"] as? [String] { p.table = table }
            let addA = strs("add_allergies").flatMap { Allergies.parse($0) }, removeA = strs("remove_allergies").flatMap { Allergies.parse($0) }
            if !addA.isEmpty || !removeA.isEmpty {
                p.allergies = merge(p.allergies ?? [], addA, removeA)
                if !(p.allergies ?? []).isEmpty, !(p.table ?? []).contains("allergies") { p.table = (p.table ?? []) + ["allergies"] }
            }
            if let diet = a["diet"] as? String { p.diet = diet == "none" ? nil : diet }
        }
    }

    /// The household's events from now to the end of next week, one per line, with what Grandma read in each
    private static func calendarLines(_ store: AppStore) -> String {
        guard let c = store.data.calendar else { return "" }
        let upcoming = c.blocks.filter { $0.end > .now }.sorted { $0.start < $1.start }.prefix(40)
        return upcoming.map { (e: BusyBlock) -> String in
            let day = e.start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
            let when: String = e.allDay == true ? day + ", all day"
                : day + " " + e.start.formatted(.dateTime.hour().minute()) + " to " + e.end.formatted(.dateTime.hour().minute())
            let r = EventRead.read(e)
            var line = "- \(when): \(e.title ?? "Busy")"
            if let place = e.location, !place.isEmpty { line += " (at \(place))" }
            if let notes = e.notes, !notes.isEmpty { line += ". Notes: \(notes.replacingOccurrences(of: "\n", with: " ").prefix(300))" }
            if let slot = r.out {
                let status = store.hasPlannedMeal(slot, on: e.start).map { $0 ? "still on the plan" : "not on the plan" }
                line += " [looks like eating out for \(slot.rawValue.lowercased())\(status.map { ", " + $0 } ?? "")]"
            }
            if r.potluck { line += " [potluck: they bring a dish]" }
            if r.hosting { line += " [guests coming]" }
            if e.free == true { line += " [marked free]" }
            return line
        }.joined(separator: "\n")
    }

    /// What Grandma knows right now: the household, both weeks, what's spoiling, deals and the recipe book
    private static func context(_ store: AppStore, _ planner: Planner) -> String {
        let h = planner.household
        func week(_ w: Week) -> String {
            store.plan(w).enumerated().map { d, meals in
                "\(Days.names[d])\(h.busy[w, default: []].contains(d) ? " (busy)" : ""): " + (meals.isEmpty ? "nothing" : meals.map { "\($0.slot.rawValue) \($0.recipeId)" }.joined(separator: ", "))
            }.joined(separator: "\n")
        }
        let book = Catalog.recipes.map(Catalog.adapted).map { r in
            "\(r.id): \(r.name), \(r.minutes) min, tags \(r.tags.joined(separator: "/")), missing \(planner.coverage(r).missing.map(\.ingredient.name).joined(separator: "/").ifEmpty("nothing"))"
        }.joined(separator: "\n")
        let soon = store.useSoon.map { "\($0.name) (\($0.daysLeft ?? 0) days)" }.joined(separator: ", ")
        let profileJSON = (try? JSONEncoder().encode(h.profile)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return """
        Today is \(Days.long(.now)) (day \(Days.today), 0 = Monday).
        Chat was opened from: \(store.data.chatContext ?? "tab:today") (the page, and the grocery or pantry item if there is one; keep to what they came here for)

        Household: \(profileJSON)

        This week:
        \(week(.this))

        Next week (\(store.data.nextApproved ? "approved" : "draft, waiting for approval")):
        \(week(.next))

        Groceries vs the $\(h.profile.budget) budget: this week about \(money(planner.budgetCheck(store.plan(.this), fromDay: Days.today).cost)) still to buy; next week about \(money(planner.budgetCheck(store.plan(.next)).cost)) (\(budgetWords(planner.budgetCheck(store.plan(.next)).difference))). Spent so far this week: \(money(store.spentThisWeek)).
        Meals left open because no dish fits: \(planner.shortfall(store.plan(.this), .this, fromDay: Days.today)) this week, \(planner.shortfall(store.plan(.next), .next)) next week.
        Use soon: \(soon.ifEmpty("nothing"))
        Shops at: \((store.data.stores ?? []).map(\.name).joined(separator: ", ").ifEmpty("not picked yet (the List has Find stores)"))
        No coupons at: \((store.data.stores ?? []).map(\.name).filter { !Catalog.runsCoupons($0) }.joined(separator: ", ").ifEmpty("none of their stores")) (everyday low prices; never offer coupons there)
        Deals: \(Catalog.deals.map { "\($0.key) \($0.save) at \($0.store)" }.joined(separator: ", "))

        Calendar (\(store.data.calendar.map { $0.source == .google ? "Google Calendar" : "sample calendar" } ?? "not connected")):
        \(calendarLines(store).ifEmpty("no events"))

        Recipe book:
        \(book)
        """
    }

    private static func budgetWords(_ diff: Double) -> String {
        abs(diff) < 2 ? "right on budget" : "\(money(abs(diff))) \(diff > 0 ? "over" : "under")"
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
                "add_dislikes": ["type": "array", "items": ["type": "string"], "description": "Foods the household does not enjoy; store these separately from strict avoids and allergies"],
                "remove_likes": strings, "remove_avoid": strings,
                "remove_dislikes": strings,
                "loved_recipes": recipeIds,
                "busy_minutes": ["type": "number", "description": "Longest cook time on a busy night"],
                "busy_days": ["type": "array", "items": ["type": "integer", "minimum": 0, "maximum": 6], "description": "Busy days every week, 0 = Monday. Replaces the current list."],
                "budget": ["type": "number", "description": "Weekly grocery budget in dollars"],
                "people": ["type": "integer"],
                "meals": ["type": "array", "items": ["type": "string", "enum": Slot.allCases.map(\.rawValue)], "description": "Which meals to plan. Replaces the current list."],
                "table": ["type": "array", "items": ["type": "string", "enum": ["kids", "picky", "allergies"]], "description": "Who's at the table. Replaces the current list."],
                "add_allergies": ["type": "array", "items": ["type": "string"], "description": "Allergy groups (peanuts, tree-nuts, dairy, eggs, shellfish, fish, gluten, soy, sesame) or ingredients"],
                "remove_allergies": strings,
                "diet": ["type": "string", "enum": ["none"] + Diets.all.map(\.id), "description": "A strict diet; none clears it"],
                "notes": ["type": "array", "items": ["type": "string"], "description": "Other lasting facts in a few words, e.g. \"cooks for a toddler\""],
            ]),
            fn("suggest_recipes", "Show recipe cards from the recipe book.", ["recipe_ids": recipeIds, "note": ["type": "string"]], ["recipe_ids"]),
            fn("propose_swap", "Offer replacements for one meal in the plan. The user picks one.", [
                "week": ["type": "string", "enum": ["this", "next"]],
                "day": ["type": "integer", "minimum": 0, "maximum": 6, "description": "0 = Monday"],
                "slot": ["type": "string", "enum": ["Breakfast", "Lunch", "Snack", "Dinner"]],
                "recipe_ids": recipeIds,
            ], ["week", "day", "slot", "recipe_ids"]),
            fn("propose_list_add", "Offer to add items to the grocery list.", ["items": strings], ["items"]),
            fn("propose_approve_next_week", "Offer the button to approve next week's plan.", [:]),
            fn("substitute_ingredient", "The household settled on a stand-in for an ingredient. Takes it off the grocery list for those meals; adds the substitute to the list if it must be bought.", [
                "ingredient": ["type": "string", "enum": Catalog.recipes.flatMap(\.ingredients).map(\.key).uniqued(), "description": "The ingredient being replaced"],
                "substitute": ["type": "string", "description": "What they'll use instead, in a few words, e.g. \"cooked chicken\""],
                "recipe_ids": ["type": "array", "items": ["type": "string", "enum": ids], "description": "Meals it applies to; leave empty for every planned meal"],
                "need_to_buy": ["type": "boolean", "description": "true if the substitute has to be bought"],
            ], ["ingredient", "substitute", "need_to_buy"]),
            fn("suggest_replies", "Reply buttons for the user's next message, in their voice, that answer or follow from what you just said. Call it with every reply.",
               ["replies": ["type": "array", "items": ["type": "string"], "maxItems": 3]], ["replies"]),
        ]
    }
}

extension Array where Element: Hashable {
    func uniqued() -> [Element] { var seen = Set<Element>(); return filter { seen.insert($0).inserted } }
}

extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
