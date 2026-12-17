import Foundation

/**
 * The planning brain, ported from the web version (src/lib/coverage.ts, why.ts, plan.ts).
 * It reads the household and the live pantry, so every answer reflects what's actually at home.
 */
struct Planner {
    let household: Household
    let pantry: [String: PantryItem]

    var profile: Profile { household.profile }

    // MARK: Coverage: what's at home and what's missing

    struct Missing: Hashable { let ingredient: RecipeIngredient; let deal: Deal? }
    struct Coverage { let have: [RecipeIngredient]; let missing: [Missing] }

    func coverage(_ r: Recipe) -> Coverage {
        var have: [RecipeIngredient] = [], missing: [Missing] = []
        for ing in r.ingredients {
            if pantry[ing.key] != nil { have.append(ing) } else { missing.append(Missing(ingredient: ing, deal: Catalog.deal(ing.key))) }
        }
        return Coverage(have: have, missing: missing)
    }

    // MARK: Why a recipe was picked. Every reason is computed from data, never written by hand.

    enum ReasonKind: String { case expiring, busy, taste, similar, deal, pantry
        var symbol: String {
            switch self {
            case .expiring: "leaf.fill"; case .busy: "clock.fill"; case .taste, .similar: "heart.fill"
            case .deal: "tag.fill"; case .pantry: "checkmark.circle.fill"
            }
        }
    }
    struct Reason: Hashable { let kind: ReasonKind; let text: String }

    /// Recipes the household said never to plan, by tag or ingredient
    /// Dislikes and allergies alike; an allergy rules out its whole family of ingredients
    var blockedFoods: Set<String> {
        let dislikes = (profile.dislikes ?? []).map { Catalog.ingredientKey(matching: $0) ?? $0.lowercased().replacingOccurrences(of: " ", with: "-") }
        return Set(profile.avoid).union(dislikes).union(Allergies.blocked(profile.allergies ?? [])).union(Diets.blocked(profile.diet))
    }

    func avoided(_ r: Recipe) -> Bool {
        let blocked = blockedFoods
        return r.tags.contains { blocked.contains($0) } || r.ingredients.contains { blocked.contains($0.key) }
    }

    /**
     * How alike two recipes are, from 0 (nothing in common) to 1 (the same dish).
     * Used to say "picked because it's like X, which you rated 5".
     *
     * Two recipes are alike when they share what defines a dish (cuisine, main ingredient, style) and
     * what goes into it. Tags weigh more than ingredients. Tags nearly every recipe carries ("quick",
     * "vegetarian") and kitchen staples (garlic, oil, onion) are left out, or everything would look alike.
     * 0 = nothing in common, 1 = the same dish. whyPicked counts 0.5 and up as similar.
     */
    static func similarity(_ a: Recipe, _ b: Recipe) -> Double {
        if a.id == b.id { return 1 }
        let broadTags: Set<String> = ["quick", "vegetarian"]
        let staples: Set<String> = ["garlic", "olive-oil", "onion", "salt", "pepper", "butter", "oil"]
        let tags = overlap(Set(a.tags).subtracting(broadTags), Set(b.tags).subtracting(broadTags))
        let food = overlap(Set(a.ingredients.map(\.key)).subtracting(staples), Set(b.ingredients.map(\.key)).subtracting(staples))
        return 0.6 * tags + 0.4 * food
    }

    /// Shared items over all items (Jaccard), 0 when both are empty
    private static func overlap(_ a: Set<String>, _ b: Set<String>) -> Double {
        let all = a.union(b).count
        return all == 0 ? 0 : Double(a.intersection(b).count) / Double(all)
    }

    func whyPicked(_ r: Recipe, _ week: Week, _ day: Int) -> [Reason] {
        var reasons: [Reason] = []
        let cov = coverage(r)

        let expiring = r.ingredients.compactMap { pantry[$0.key] }.filter(\.useSoon)
        if !expiring.isEmpty {
            reasons.append(Reason(kind: .expiring, text: "Uses the \(expiring.map { $0.name.lowercased() }.joined(separator: " and ")) before it goes off."))
        }
        if household.busy[week, default: []].contains(day) {
            if let prep = Catalog.prep[r.id], r.minutes > 10 || prep.when == .nightBefore {
                let ahead = prep.when == .nightBefore ? "made the night before" : "made ahead at the weekend"
                reasons.append(Reason(kind: .busy, text: "\(Days.names[day]) is busy, so this is \(ahead)\(prep.reheat.map { " and takes \($0) minutes to warm" } ?? "")."))
            } else if r.minutes <= profile.busyMinutes {
                reasons.append(Reason(kind: .busy, text: "\(Days.names[day]) is busy, and this takes \(r.minutes) minutes."))
            }
        }
        let loved = profile.ratings
            .filter { $0.value >= 4 && $0.key != r.id }
            .compactMap { id, stars in Catalog.recipe(id).map { (recipe: $0, stars: stars, score: Planner.similarity(r, $0)) } }
            .filter { $0.score >= 0.5 }
            .max { $0.score < $1.score }
        if let loved {
            reasons.append(Reason(kind: .similar, text: "Similar to \(loved.recipe.name.lowercased()), which you rated \(loved.stars) out of 5."))
        } else if let mine = profile.ratings[r.id], mine >= 4 {
            reasons.append(Reason(kind: .similar, text: "You rated this \(mine) out of 5."))
        }
        let liked = r.tags.filter { profile.likes.contains($0) }
        if !liked.isEmpty { reasons.append(Reason(kind: .taste, text: "Matches what you like: \(liked.joined(separator: ", ")).")) }
        if cov.missing.isEmpty { reasons.append(Reason(kind: .pantry, text: "Everything is already in your kitchen.")) }
        if let onSale = cov.missing.first(where: { $0.deal != nil }), let d = onSale.deal {
            reasons.append(Reason(kind: .deal, text: "\(isAre(onSale.ingredient.name)) \(d.save) at \(d.store)."))
        }
        return reasons
    }

    // MARK: Planning

    static func fits(_ r: Recipe, _ slot: Slot) -> Bool {
        switch slot {
        case .breakfast: r.tags.contains("breakfast")
        case .lunch: r.tags.contains("lunch") || (r.minutes <= 15 && !r.tags.contains("breakfast") && !r.tags.contains("snack"))
        case .snack: r.tags.contains("snack")
        case .dinner: !r.tags.contains("breakfast") && !r.tags.contains("lunch") && !r.tags.contains("snack")
        }
    }

    struct Scored { let recipe: Recipe; let reasons: [Reason]; let score: Int }

    /// One point per reason, plus one when nothing needs buying
    private func score(_ r: Recipe, _ week: Week, _ day: Int) -> Scored {
        let reasons = whyPicked(r, week, day)
        return Scored(recipe: r, reasons: reasons, score: reasons.count + (coverage(r).missing.isEmpty ? 1 : 0))
    }

    /// Right kind of meal, nothing avoided, quick enough on busy days
    private func candidates(_ slot: Slot, _ week: Week, _ day: Int) -> [Recipe] {
        let busy = household.busy[week, default: []].contains(day)
        return Catalog.recipes.map(Catalog.adapted).filter { Planner.fits($0, slot) && !avoided($0) && (!busy || quickEnough($0, slot)) }
    }

    /**
     * On a busy day: breakfast and lunch take 10 minutes or were made ahead (overnight oats); dinner fits
     * the household's busy-night minutes or is a batch dish made at the weekend that only needs warming.
     * Snacks are grabbed, so any will do.
     */
    func quickEnough(_ r: Recipe, _ slot: Slot) -> Bool {
        switch slot {
        case .breakfast, .lunch: r.minutes <= 10 || Catalog.prep[r.id] != nil
        case .dinner: r.minutes <= profile.busyMinutes || Catalog.prep[r.id]?.reheat != nil
        case .snack: true
        }
    }

    /// Other recipes Grandma would put in this slot, best first
    func alternatives(_ week: Week, _ day: Int, _ slot: Slot, meals: [PlannedMeal], count: Int = 3) -> [Scored] {
        let taken = Set(meals.map(\.recipeId))
        return candidates(slot, week, day)
            .filter { !taken.contains($0.id) }
            .map { score($0, week, day) }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.recipe.minutes < $1.recipe.minutes }
            .prefix(count).map { $0 }
    }

    /**
     * Drafts a week. Days before fromDay are copied from keep (meals already eaten stay as they were).
     * Dinners don't repeat within a week; breakfasts, lunches and snacks may repeat twice. When allergies leave too
     * few dishes, the least-used one repeats rather than leaving a meal empty.
     */
    /// How many times a dish may appear in a week before the slot is left for the household to fill
    static let maxRepeats: [Slot: Int] = [.breakfast: 3, .lunch: 2, .snack: 3, .dinner: 2]

    /**
     * Drafts a week. Grandma prefers what fits best (reasons, what's at home), then keeps an eye on the
     * budget: a dish whose new groceries would take the week past it loses out to one that doesn't, but
     * groceries never land exactly on budget, so a little over or under is fine. A dish appears at most
     * `maxRepeats` times; when the recipe book runs out of dishes that fit (a strict diet, allergies), the
     * slot stays empty rather than the same dish every night (see `shortfall`). On a busy night with
     * nothing quick enough, the quickest dish that fits is used.
     *
     * `other` is the neighbouring week's plan: dishes on it are passed over while something else fits,
     * so next week isn't a copy of this one.
     */
    func draftWeek(_ week: Week, fromDay: Int = 0, keep: WeekPlan = [], other: WeekPlan = []) -> WeekPlan {
        let eatenOther = Set(other.flatMap { $0 }.map(\.recipeId))
        var used: [String: Int] = [:]
        var days: WeekPlan = []
        var buying: [String: Double] = [:] // ingredient key → price, for the budget
        let budget = Double(profile.budget)
        func newCost(_ r: Recipe) -> Double {
            coverage(r).missing.filter { buying[$0.ingredient.key] == nil }
                .reduce(0) { $0 + (Catalog.prices[$1.ingredient.key] ?? 3) - ($1.deal?.amount ?? 0) }
        }
        func buy(_ r: Recipe) { for m in coverage(r).missing { buying[m.ingredient.key] = (Catalog.prices[m.ingredient.key] ?? 3) - (m.deal?.amount ?? 0) } }
        for day in 0..<7 {
            if day < fromDay, day < keep.count {
                days.append(keep[day])
                for m in keep[day] {
                    used[m.recipeId, default: 0] += 1
                    if let r = Catalog.recipe(m.recipeId) { buy(r) }
                }
                continue
            }
            var meals: [PlannedMeal] = []
            for slot in Slot.allCases where profile.meals.contains(slot) && household.eatingOut(week, day, slot) == nil {
                let cap = Self.maxRepeats[slot] ?? 2
                let soft = slot == .dinner ? 1 : 2
                // Rotate ties by day so the week doesn't feel repetitive
                let tie = { (r: Recipe) in (r.minutes + day * 7) % 13 }
                var all = candidates(slot, week, day)
                if all.isEmpty, household.busy[week, default: []].contains(day) {
                    // Nothing quick enough on a busy day: the quickest dish that fits beats an empty slot
                    let any = Catalog.recipes.map(Catalog.adapted).filter { Planner.fits($0, slot) && !avoided($0) }
                    if let quickest = any.map(\.minutes).min() { all = any.filter { $0.minutes == quickest } }
                }
                let allowed = all.filter { used[$0.id, default: 0] < cap }
                let fresh = allowed.filter { used[$0.id, default: 0] < soft }
                let novel = fresh.filter { !eatenOther.contains($0.id) }
                let pool = !novel.isEmpty ? novel : !fresh.isEmpty ? fresh : allowed
                let spent = buying.values.reduce(0, +)
                let best = pool
                    .map { (scored: score($0, week, day), over: spent + newCost($0) > budget) }
                    .min { a, b in
                        if a.over != b.over { return !a.over } // within budget first
                        if a.scored.score != b.scored.score { return a.scored.score > b.scored.score }
                        return (used[a.scored.recipe.id, default: 0], tie(a.scored.recipe)) < (used[b.scored.recipe.id, default: 0], tie(b.scored.recipe))
                    }
                guard let best else { continue } // the book has run out of dishes for this slot
                meals.append(PlannedMeal(slot: slot, recipeId: best.scored.recipe.id))
                used[best.scored.recipe.id, default: 0] += 1
                buy(best.scored.recipe)
            }
            days.append(meals)
        }
        return days
    }

    /// Meals the household asked for that the draft couldn't fill (from `fromDay` on)
    func shortfall(_ plan: WeekPlan, _ week: Week, fromDay: Int = 0) -> Int {
        plan.enumerated().filter { $0.offset >= fromDay }.reduce(0) { n, day in
            n + profile.meals.filter { slot in !day.element.contains { $0.slot == slot } && household.eatingOut(week, day.offset, slot) == nil }.count
        }
    }

    /// Groceries for a week against the budget: the cost, and how far over (+) or under (−)
    func budgetCheck(_ plan: WeekPlan, fromDay: Int = 0) -> (cost: Double, difference: Double) {
        let cost = weekGroceries(plan, fromDay: fromDay).cost
        return (cost, cost - Double(profile.budget))
    }

    // MARK: Groceries

    struct Grocery: Hashable {
        let key: String
        let name: String
        let price: Double
        let save: Double
        let store: String?
        let deal: String?
        var forMeals: [String]
    }

    /// Everything a week still needs from the store, with estimated cost, deal savings and which meals need it
    func weekGroceries(_ plan: WeekPlan, fromDay: Int = 0) -> (items: [Grocery], cost: Double, saved: Double) {
        var needed: [String: Grocery] = [:], order: [String] = []
        for meal in plan.dropFirst(fromDay).flatMap({ $0 }) {
            guard let r = Catalog.recipe(meal.recipeId) else { continue }
            for m in coverage(r).missing {
                let k = m.ingredient.key
                if needed[k] == nil {
                    order.append(k)
                    needed[k] = Grocery(key: k, name: m.ingredient.name, price: Catalog.estimatedPrice(k), save: m.deal?.amount ?? 0,
                                        store: m.deal?.store, deal: m.deal?.save, forMeals: [])
                }
                if !needed[k]!.forMeals.contains(r.name) { needed[k]!.forMeals.append(r.name) }
            }
        }
        let items = order.compactMap { needed[$0] }
        return (items, items.reduce(0) { $0 + $1.price - $1.save }, items.reduce(0) { $0 + $1.save })
    }
}
