import Foundation

extension Planner {
    /**
     * Grandma's proactive suggestions (web: src/lib/nudges.ts). Each is computed from the plan, pantry and
     * deals, and waits on Today for the household's OK before anything changes.
     */
    func suggestions(_ weeks: [Week: WeekPlan], clipped: [String]) -> [Approval] {
        var out: [Approval] = []
        let today = Days.today
        let thisWeek = weeks[.this] ?? []

        // The calendar says they're eating out, but the meal is still planned (it was drafted before the event)
        for day in today..<7 where day < thisWeek.count {
            for m in thisWeek[day] {
                guard let event = household.eatingOut(.this, day, m.slot), let r = Catalog.recipe(m.recipeId) else { continue }
                let when = day == today ? "today" : Days.names[day]
                out.append(Approval(
                    id: "out-\(day)-\(m.slot.rawValue)",
                    text: "Your calendar has \(event) \(when == "today" ? "today" : "on \(when)"), so you're eating out. Take the \(r.name.lowercased()) off \(when == "today" ? "today's" : "\(when)'s") \(m.slot.rawValue.lowercased())? Its groceries leave the list too.",
                    action: "Take it off",
                    effect: .init(week: .this, day: day, slot: m.slot, recipeId: "")))
            }
        }

        // A long dinner on a busy night
        for day in today..<7 where household.busy[.this, default: []].contains(day) && day < thisWeek.count {
            guard let dinner = thisWeek[day].first(where: { $0.slot == .dinner }), let r = Catalog.recipe(dinner.recipeId),
                  r.minutes > profile.busyMinutes,
                  let alt = alternatives(.this, day, .dinner, meals: thisWeek[day], count: 1).first else { continue }
            out.append(Approval(
                id: "busy-\(day)",
                text: "\(day == today ? "Tonight" : "\(Days.names[day]) night") looks busy. Swap the \(r.name.lowercased()) (\(r.minutes) min) for \(alt.recipe.name.lowercased()) (\(alt.recipe.minutes) min)?",
                action: "Swap it",
                effect: .init(week: .this, day: day, slot: .dinner, recipeId: alt.recipe.id)))
        }

        // Something about to spoil that no meal in the next two days uses: move a later meal that uses it up
        let soon = thisWeek.dropFirst(today).prefix(2).flatMap { $0 }.compactMap { Catalog.recipe($0.recipeId) }
        let tomorrow = today + 1
        if tomorrow < 7, let item = pantry.values.sorted(by: { $0.key < $1.key }).first(where: { item in
            (item.daysLeft ?? 99) <= 1 && !soon.contains { $0.ingredients.contains { $0.key == item.key } }
        }) {
            let later = thisWeek.dropFirst(tomorrow + 1).flatMap { $0 }
                .first { Catalog.recipe($0.recipeId)?.ingredients.contains { $0.key == item.key } ?? false }
            if let later, let r = Catalog.recipe(later.recipeId) {
                out.append(Approval(
                    id: "expiring-\(item.key)",
                    text: "The \(item.name.lowercased()) runs out after tomorrow. Move the \(r.name.lowercased()) up to tomorrow's \(later.slot.rawValue.lowercased())?",
                    action: "Move it",
                    effect: .init(week: .this, day: tomorrow, slot: later.slot, recipeId: r.id)))
            }
        }

        // A deal on something the plan needs (at most two, so plan changes stay visible)
        for week in Week.allCases {
            let from = week == .this ? today : 0
            for (i, meals) in (weeks[week] ?? []).dropFirst(from).enumerated() {
                for m in meals {
                    guard let r = Catalog.recipe(m.recipeId),
                          let deal = coverage(r).missing.compactMap(\.deal).first(where: { !clipped.contains($0.key) }),
                          !out.contains(where: { $0.clip == deal.key }), out.filter({ $0.clip != nil }).count < 2,
                          let ing = r.ingredients.first(where: { $0.key == deal.key }) else { continue }
                    out.append(Approval(
                        id: "deal-\(deal.key)",
                        text: "\(isAre(ing.name)) \(deal.save) at \(deal.store). Clip the coupon for the \(r.name.lowercased()) \(week == .next ? "next " : "")\(Days.names[from + i])?",
                        action: "Clip it",
                        clip: deal.key))
                }
            }
        }

        var seen = Set<String>()
        return out.filter { seen.insert($0.id).inserted }.prefix(4).map { $0 }
    }

    // MARK: The grocery list (web: src/lib/list.ts)

    struct ListItem: Hashable, Identifiable {
        var id: String { name }
        let name: String
        var key: String? // the catalogue ingredient, for planned items
        var price: Double?
        var save: Double = 0
        var deal: String?
        var store: String?
        var dealKey: String?
        var forMeals: [String] = []
    }
    struct ListSection: Identifiable { let id: String; let title: String; let items: [ListItem] }

    func groceryList(_ weeks: [Week: WeekPlan], nextApproved: Bool, manual: [String]) -> (sections: [ListSection], all: [ListItem], cost: Double, saved: Double) {
        let toItems = { (g: [Grocery]) in
            g.map { ListItem(name: $0.name, key: $0.key, price: $0.price, save: $0.save, deal: $0.deal, store: $0.store, dealKey: $0.save > 0 ? $0.key : nil, forMeals: $0.forMeals) }
        }
        let thisWeek = toItems(weekGroceries(weeks[.this] ?? [], fromDay: Days.today).items)
        let nextWeek = nextApproved
            ? toItems(weekGroceries(weeks[.next] ?? []).items).filter { n in !thisWeek.contains { $0.name == n.name } }
            : []
        let planned = Set((thisWeek + nextWeek).map { $0.name.lowercased() })
        // Your own items: Grandma looks for a coupon for each one too
        let yours = manual.filter { !planned.contains($0.lowercased()) }.map { name -> ListItem in
            let key = Catalog.ingredientKey(matching: name)
            let lower = name.lowercased()
            let deal = key.flatMap(Catalog.deal) ?? Catalog.deals.first { lower.contains($0.key.replacingOccurrences(of: "-", with: " ")) }
            return ListItem(name: name, key: key, price: deal.flatMap { Catalog.prices[$0.key] }, save: deal?.amount ?? 0,
                            deal: deal?.save, store: deal?.store, dealKey: deal?.key)
        }
        let sections = [
            ListSection(id: "this", title: "For this week", items: thisWeek),
            ListSection(id: "next", title: "For next week", items: nextWeek),
            ListSection(id: "you", title: "Added by you", items: yours),
        ].filter { !$0.items.isEmpty || $0.id == "you" }
        let all = sections.flatMap(\.items)
        return (sections, all, all.reduce(0) { $0 + ($1.price ?? 0) - $1.save }, all.reduce(0) { $0 + $1.save })
    }
}
