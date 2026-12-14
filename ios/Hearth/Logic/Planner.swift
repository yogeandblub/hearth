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
            case .expiring: "leaf.fill"; case .busy: "bolt.fill"; case .taste, .similar: "heart.fill"
            case .deal: "tag.fill"; case .pantry: "checkmark.circle.fill"
            }
        }
    }
    struct Reason: Hashable { let kind: ReasonKind; let text: String }

    /// Recipes the household said never to plan, by tag or ingredient
    func avoided(_ r: Recipe) -> Bool {
        r.tags.contains { profile.avoid.contains($0) } || r.ingredients.contains { profile.avoid.contains($0.key) }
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
        if household.busy[week, default: []].contains(day) && r.minutes <= profile.busyMinutes {
            reasons.append(Reason(kind: .busy, text: "\(Days.names[day]) is a busy night, and this takes \(r.minutes) minutes."))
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
        case .lunch: r.tags.contains("lunch") || (r.minutes <= 15 && !r.tags.contains("breakfast"))
        case .dinner: !r.tags.contains("breakfast") && !r.tags.contains("lunch")
        }
    }

    struct Scored { let recipe: Recipe; let reasons: [Reason]; let score: Int }

    /// One point per reason, plus one when nothing needs buying
    private func score(_ r: Recipe, _ week: Week, _ day: Int) -> Scored {
        let reasons = whyPicked(r, week, day)
        return Scored(recipe: r, reasons: reasons, score: reasons.count + (coverage(r).missing.isEmpty ? 1 : 0))
    }

    /// Right kind of meal, nothing avoided, quick enough on busy nights
    private func candidates(_ slot: Slot, _ week: Week, _ day: Int) -> [Recipe] {
        let busy = slot == .dinner && household.busy[week, default: []].contains(day)
        return Catalog.recipes.filter { Planner.fits($0, slot) && !avoided($0) && (!busy || $0.minutes <= profile.busyMinutes) }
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
     * Dinners don't repeat within a week; breakfasts and lunches may repeat twice.
     */
    func draftWeek(_ week: Week, fromDay: Int = 0, keep: WeekPlan = []) -> WeekPlan {
        var used: [String: Int] = [:]
        var days: WeekPlan = []
        for day in 0..<7 {
            if day < fromDay, day < keep.count {
                days.append(keep[day])
                keep[day].forEach { used[$0.recipeId, default: 0] += 1 }
                continue
            }
            var meals: [PlannedMeal] = []
            for slot in Slot.allCases where profile.meals.contains(slot) {
                let limit = slot == .dinner ? 1 : 2
                // Rotate ties by day so the week doesn't feel repetitive
                let tie = { (r: Recipe) in (r.minutes + day * 7) % 13 }
                let best = candidates(slot, week, day)
                    .filter { used[$0.id, default: 0] < limit }
                    .map { score($0, week, day) }
                    .min { $0.score != $1.score ? $0.score > $1.score : tie($0.recipe) < tie($1.recipe) }
                guard let best else { continue }
                meals.append(PlannedMeal(slot: slot, recipeId: best.recipe.id))
                used[best.recipe.id, default: 0] += 1
            }
            days.append(meals)
        }
        return days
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
                    needed[k] = Grocery(key: k, name: m.ingredient.name, price: Catalog.prices[k] ?? 3, save: m.deal?.amount ?? 0,
                                        store: m.deal?.store, deal: m.deal?.save, forMeals: [])
                }
                if !needed[k]!.forMeals.contains(r.name) { needed[k]!.forMeals.append(r.name) }
            }
        }
        let items = order.compactMap { needed[$0] }
        return (items, items.reduce(0) { $0 + $1.price - $1.save }, items.reduce(0) { $0 + $1.save })
    }
}
