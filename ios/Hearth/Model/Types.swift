import Foundation

// The app's data, ported from the web version (src/data/types.ts). Everything is Codable so the
// store can save it to disk as one JSON file.

enum Slot: String, Codable, CaseIterable, Identifiable {
    case breakfast = "Breakfast", lunch = "Lunch", dinner = "Dinner"
    var id: String { rawValue }
    var symbol: String {
        switch self { case .breakfast: "sunrise.fill"; case .lunch: "sun.max.fill"; case .dinner: "moon.stars.fill" }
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
}

/// Everything the planning logic needs to know about the household
/// The profile plus its busy nights: the ones the household told us, merged with the ones the calendar shows
struct Household {
    let profile: Profile
    let busy: [Week: [Int]]
    init(profile: Profile, calendar: CalendarSync? = nil) {
        self.profile = profile
        let fromCalendar = calendar.map { BusyNights.nights($0.blocks) } ?? [:]
        busy = Dictionary(uniqueKeysWithValues: [Week.this, .next].map { w in
            (w, Array(Set(profile.busyDays + fromCalendar[w, default: []])).sorted())
        })
    }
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

/// An action card under one of Grandma's chat messages
enum Card: Codable, Hashable {
    case recipe(recipeId: String, week: Week, day: Int, slot: Slot?, note: String?)
    case swap(recipeId: String, week: Week, day: Int, slot: Slot, note: String?, done: Bool)
    case approveWeek(done: Bool)
    case listAdd(items: [String], done: Bool)
    case learned(facts: [String])
}

struct Message: Codable, Hashable, Identifiable {
    enum From: String, Codable { case agent, you }
    var id = UUID()
    let from: From
    let text: String
    var cards: [Card] = []
}
