import Foundation

// The app's data, ported from the web version (src/data/types.ts). Everything is Codable so the
// store can save it to disk as one JSON file.

enum Slot: String, Codable, CaseIterable, Identifiable {
    case breakfast = "Breakfast", lunch = "Lunch", snack = "Snack", dinner = "Dinner"
    var id: String { rawValue }
    var symbol: String {
        switch self { case .breakfast: "sunrise.fill"; case .lunch: "sun.max.fill"; case .snack: "carrot.fill"; case .dinner: "moon.stars.fill" }
    }
}

enum Week: String, Codable, CaseIterable, Identifiable {
    case this, next
    var id: String { rawValue }
}

struct RecipeIngredient: Codable, Hashable {
    let key: String // matches a pantry key
    let name: String
    let qty: String
}

struct Recipe: Identifiable, Hashable {
    let id: String
    let name: String
    let minutes: Int
    let servings: Int
    let tags: [String]
    let tint: UInt32 // placeholder colour until a photo exists
    let ingredients: [RecipeIngredient]
    let steps: [String]
    var scaledFrom: Int? = nil // the servings the recipe was written for, when amounts were scaled for the household
}

/// Something in the kitchen. Expiry is a real date, so "2 days left" counts down by itself.
struct PantryItem: Codable, Hashable, Identifiable {
    var id: String { key }
    let key: String
    var name: String
    var expires: Date?

    var daysLeft: Int? {
        guard let expires else { return nil }
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: cal.startOfDay(for: expires)).day
    }
    var useSoon: Bool { (daysLeft ?? 99) <= 3 }
}

struct Deal: Codable, Hashable {
    let key: String
    let store: String
    let save: String
    let amount: Double
}

struct PlannedMeal: Codable, Hashable {
    let slot: Slot
    let recipeId: String
}

typealias WeekPlan = [[PlannedMeal]] // 7 days, Monday first

/// What the household told Grandma. Every plan starts from this.
struct Profile: Codable, Hashable {
    var people: Int
    var meals: [Slot]
    var likes: [String]
    var avoid: [String]
    var busyDays: [Int] // 0 = Monday
    var busyMinutes: Int
    var ratings: [String: Int]
    var budget: Int
    var notes: [String]
    var table: [String]? = nil // who's eating, from onboarding: "kids", "picky", "allergies"; nil on older saves
    var allergies: [String]? = nil // `Allergies` group ids, ingredient keys, or typed words; never planned
    var diet: String? = nil // "vegetarian", "pescatarian" or "vegan" (`Diets`); strict like allergies
    var dislikes: [String]? = nil // foods they don't enjoy; kept separate from strict avoids and allergies
}

/// Everything the planning logic needs to know about the household
/// The profile plus its busy nights: the ones the household told us, merged with the ones the calendar shows
struct Household {
    let profile: Profile
    let busy: [Week: [Int]]
    /// Meals the calendar says they're eating out ("Dinner at Sam's"): never planned or bought for
    let out: [Week: [Int: [Slot: String]]]
    init(profile: Profile, calendar: CalendarSync? = nil) {
        self.profile = profile
        out = calendar.map { EventRead.mealsOut($0.blocks) } ?? [:]
        let fromCalendar = calendar.map { BusyNights.nights($0.blocks) } ?? [:]
        busy = Dictionary(uniqueKeysWithValues: [Week.this, .next].map { w in
            (w, Array(Set(profile.busyDays + fromCalendar[w, default: []])).sorted())
        })
    }

    /// The event that has them eating this meal out, if any
    func eatingOut(_ week: Week, _ day: Int, _ slot: Slot) -> String? { out[week]?[day]?[slot] }
}

/// Something Grandma wants to do that needs the household's OK first
struct Approval: Codable, Hashable, Identifiable {
    struct Effect: Codable, Hashable { let week: Week; let day: Int; let slot: Slot; let recipeId: String }
    let id: String
    let text: String
    let action: String
    var effect: Effect?
    var clip: String? // deal key
}

/// The week and meal a chat swap was proposed for, including an originally empty slot.
struct SwapSnapshot: Codable, Hashable {
    let weekStart: Date
    let recipeId: String?
}

/// An action card under one of Grandma's chat messages
enum Card: Codable, Hashable {
    case recipe(recipeId: String, week: Week, day: Int, slot: Slot?, note: String?)
    case swap(recipeId: String, week: Week, day: Int, slot: Slot, note: String?, done: Bool, expected: SwapSnapshot? = nil)
    case approveWeek(done: Bool)
    case listAdd(items: [String], done: Bool)
    case learned(facts: [String])
    /// "Saved to your household", with what it changed so Undo can put it back
    case saved(facts: [String], undo: ProfileUndo, undone: Bool)
    /// Grandma asking where they shop, with a button to find stores nearby
    case findStores(done: Bool)
    /// An ingredient swapped for something else: off the list, and the substitute on it if it must be bought
    case substituted(ingredient: String, with: String, added: Bool, undone: Bool)
}

/**
 * What one "saved to your household" changed, so it can be taken back without touching anything learned
 * since: what was added or removed from the lists, and the old values of anything that was set.
 */
struct ProfileUndo: Codable, Hashable {
    var addedLikes: [String] = [], removedLikes: [String] = []
    var addedAvoid: [String] = [], removedAvoid: [String] = []
    var addedDislikes: [String]? = nil, removedDislikes: [String]? = nil // optional so saved chat actions from older app versions still decode
    var addedNotes: [String] = [], removedNotes: [String] = []
    var ratings: [String: Int?] = [:] // the rating before, nil if there wasn't one
    var busyMinutes: Int?, budget: Int?, people: Int?, busyDays: [Int]?
    var meals: [Slot]?, table: [String]??, allergies: [String]??
    var after: Profile // the profile right after, to tell whether a value was changed again since

    init(before: Profile, after: Profile) {
        self.after = after
        addedLikes = after.likes.filter { !before.likes.contains($0) }
        removedLikes = before.likes.filter { !after.likes.contains($0) }
        addedAvoid = after.avoid.filter { !before.avoid.contains($0) }
        removedAvoid = before.avoid.filter { !after.avoid.contains($0) }
        addedDislikes = (after.dislikes ?? []).filter { !(before.dislikes ?? []).contains($0) }
        removedDislikes = (before.dislikes ?? []).filter { !(after.dislikes ?? []).contains($0) }
        addedNotes = after.notes.filter { !before.notes.contains($0) }
        removedNotes = before.notes.filter { !after.notes.contains($0) }
        for (id, r) in after.ratings where before.ratings[id] != r { ratings[id] = before.ratings[id] }
        if before.busyMinutes != after.busyMinutes { busyMinutes = before.busyMinutes }
        if before.budget != after.budget { budget = before.budget }
        if before.people != after.people { people = before.people }
        if before.busyDays != after.busyDays { busyDays = before.busyDays }
        if before.meals != after.meals { meals = before.meals }
        if before.table != after.table { table = .some(before.table) }
        if before.allergies != after.allergies { allergies = .some(before.allergies) }
        if before.diet != after.diet { diet = .some(before.diet) }
    }

    var isEmpty: Bool { facts.isEmpty && removedNotes.isEmpty }

    var diet: String??

    /// What actually changed, in plain words for the "Saved to your household" card
    var facts: [String] {
        let word = { (k: String) in k.replacingOccurrences(of: "-", with: " ").capitalizedFirst }
        var out = addedLikes.map { "Likes \(word($0))" } + removedLikes.map { "No longer: \(word($0).lowercased())" }
        out += addedAvoid.map { "Avoids \(word($0).lowercased())" } + removedAvoid.map { "Eats \(word($0).lowercased()) again" }
        out += (addedDislikes ?? []).map { "Does not like \(word($0).lowercased())" } + (removedDislikes ?? []).map { "Likes \(word($0).lowercased()) again" }
        for (id, _) in ratings { if let r = Catalog.recipe(id), after.ratings[id] == 5 { out.append("Loves \(r.name.lowercased())") } }
        if busyMinutes != nil { out.append("Busy nights: \(after.busyMinutes) minutes at most") }
        if busyDays != nil { out.append(after.busyDays.isEmpty ? "No busy days" : "Busy on \(after.busyDays.sorted().map { Days.names[$0] }.joined(separator: ", "))") }
        if budget != nil { out.append("Budget $\(after.budget) a week") }
        if people != nil { out.append("Cooking for \(after.people)") }
        if meals != nil { out.append("Planning \(after.meals.map { $0.rawValue.lowercased() }.joined(separator: ", "))") }
        if table != nil { out.append("At the table: \(((after.table ?? []).filter { $0 != "allergies" }.map { $0 == "kids" ? "kids" : "picky eaters" }).joined(separator: ", ").ifEmpty("grown-ups"))") }
        if allergies != nil { out.append((after.allergies ?? []).isEmpty ? "No allergies" : "Allergies: \((after.allergies ?? []).map(Allergies.name).joined(separator: ", "))") }
        if diet != nil { out.append(Diets.name(after.diet).map { "\($0), strictly" } ?? "No special diet") }
        out += addedNotes.map(\.capitalizedFirst)
        return out
    }

    /// Puts back what this change did; values changed again since are left alone
    func revert(_ p: inout Profile) {
        p.likes.removeAll { addedLikes.contains($0) }
        p.likes += removedLikes.filter { !p.likes.contains($0) }
        p.avoid.removeAll { addedAvoid.contains($0) }
        p.avoid += removedAvoid.filter { !p.avoid.contains($0) }
        var dislikes = p.dislikes ?? []
        dislikes.removeAll { (addedDislikes ?? []).contains($0) }
        dislikes += (removedDislikes ?? []).filter { !dislikes.contains($0) }
        p.dislikes = dislikes.isEmpty ? nil : dislikes
        p.notes.removeAll { addedNotes.contains($0) }
        p.notes += removedNotes.filter { !p.notes.contains($0) }
        for (id, old) in ratings where p.ratings[id] == after.ratings[id] { p.ratings[id] = old }
        if let v = busyMinutes, p.busyMinutes == after.busyMinutes { p.busyMinutes = v }
        if let v = budget, p.budget == after.budget { p.budget = v }
        if let v = people, p.people == after.people { p.people = v }
        if let v = busyDays, p.busyDays == after.busyDays { p.busyDays = v }
        if let v = meals, p.meals == after.meals { p.meals = v }
        if let v = table, p.table == after.table { p.table = v }
        if let v = allergies, p.allergies == after.allergies { p.allergies = v }
        if let v = diet, p.diet == after.diet { p.diet = v }
    }
}

/**
 * The household's stand-in for an ingredient ("tofu" for salmon fillets). The recipe itself changes:
 * `Catalog.recipe` swaps the ingredient and rewrites the name and steps, so the list, coverage, Recipe
 * and Cook all follow. If they already have the substitute, it's put in the pantry; otherwise it lands
 * on the list like any missing ingredient.
 */
struct Substitution: Codable, Hashable {
    let ingredient: String   // catalogue key being replaced
    let with: String         // what they'll use, in their words
    var recipes: [String]    // recipe ids it covers; empty means every recipe
    var addedToList: String? // older saves only
    var key: String? = nil   // the substitute's ingredient key (a catalogue key when it matches one)

    var substituteKey: String { key ?? Catalog.ingredientKey(matching: with) ?? "sub-" + with.lowercased().replacingOccurrences(of: " ", with: "-") }
    func covers(_ recipeId: String) -> Bool { recipes.isEmpty || recipes.contains(recipeId) }
}

/// A grocery store the household shops at, found near them with Apple Maps
struct GroceryStore: Codable, Hashable, Identifiable {
    var id: String { name + "|" + address }
    let name: String
    let address: String
    var distance: Double? // metres from where they searched
}

/// A shop paid for: what went into the pantry, and what it cost after coupons
struct Purchase: Codable, Hashable {
    let date: Date
    let items: [String]
    let total: Double
    let saved: Double
}

struct Message: Codable, Hashable, Identifiable {
    enum From: String, Codable { case agent, you }
    var id = UUID()
    let from: From
    var text: String
    var cards: [Card] = []
    /// Grandma's suggested answers to this message, shown as chips under the chat (optional so old saves load)
    var replies: [String]? = nil
}
