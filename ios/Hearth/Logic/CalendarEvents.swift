import Foundation

/**
 * What Grandma reads in a calendar event, from its title and description:
 * - eating out ("Dinner at Sam's", "Lunch with Priya", "Reservation at 7:30", "lunch is catered"): she
 *   leaves that meal off the plan, so nothing is cooked or bought for it
 * - a potluck ("Holiday potluck", "bring a side"): she suggests a dish to bring
 * - guests ("Hosting the Lees", "friends over"): they're cooking at home, for more people
 * Which meal comes from the words ("lunch") or else the time it starts. The model gets every event too,
 * so in chat Grandma can reason about anything these rules don't catch.
 */
enum EventRead {
    struct Reading: Hashable {
        var out: Slot?        // a meal they're eating away from home
        var potluck = false   // they need to bring a dish
        var hosting = false   // people are coming over
    }

    static func read(_ e: BusyBlock) -> Reading {
        let text = [e.title, e.notes].compactMap { $0 }.joined(separator: " ").lowercased()
        guard !text.isEmpty, e.free != true else { return Reading() }
        let has = { (words: [String]) in words.contains { text.contains($0) } }
        var r = Reading()
        r.potluck = has(["potluck", "pot luck", "bring a dish", "bring a side", "bring a dessert", "bring something", "bring food"])
        r.hosting = has(["hosting", "guests", "friends over", "people over", "at ours", "at our place", "at our house", "come over", "coming over"])
        guard !r.hosting else { return r } // a dinner at home is still cooked at home
        let hour = Calendar.current.component(.hour, from: e.start)
        let mealWords = ["dinner", "supper", "lunch", "brunch", "breakfast", "restaurant", "reservation", "date night",
                         "catered", "food provided", "dinner provided", "lunch provided", "banquet", "gala", "wedding", "bbq", "barbecue"]
        guard r.potluck || has(mealWords) else { return r }
        if e.allDay == true {
            // "Catered lunch" on an all-day offsite still means lunch out
            if has(["lunch", "catered"]) { r.out = .lunch } else if has(["dinner", "supper"]) { r.out = .dinner }
            return r
        }
        if has(["breakfast"]) { r.out = .breakfast }
        else if has(["lunch", "catered"]) && hour < 16 { r.out = .lunch }
        else if has(["brunch"]) { r.out = hour < 11 ? .breakfast : .lunch }
        else if has(["dinner", "supper", "date night"]) { r.out = .dinner }
        else { r.out = hour < 11 ? .breakfast : hour < 15 ? .lunch : hour >= 16 ? .dinner : nil }
        return r
    }

    /// Meals eaten away from home, by week and day: which slot, and the event that says so
    static func mealsOut(_ events: [BusyBlock]) -> [Week: [Int: [Slot: String]]] {
        var out: [Week: [Int: [Slot: String]]] = [.this: [:], .next: [:]]
        for week in [Week.this, .next] {
            for d in 0..<7 {
                let date = Days.date(week, d)
                let next = Calendar.current.date(byAdding: .day, value: 1, to: date)!
                for e in events where e.start >= date && e.start < next {
                    if let slot = read(e).out { out[week, default: [:]][d, default: [:]][slot] = e.title ?? "an event" }
                }
            }
        }
        return out
    }

    /// Which week and day a date falls on, when it's this week or next
    static func place(_ date: Date) -> (week: Week, day: Int)? {
        let start = Calendar.current.startOfDay(for: date)
        for w in [Week.this, .next] { for d in 0..<7 where Days.date(w, d) == start { return (w, d) } }
        return nil
    }

    /// What Grandma did about an event, for its detail sheet
    static func explain(_ e: BusyBlock, busy: Bool) -> String? {
        let r = read(e)
        if let slot = r.out { return "You're eating out, so I left \(slot.rawValue.lowercased()) off the plan and the list." }
        if r.potluck { return "It's a potluck. I can suggest a dish to bring that you have most of." }
        if r.hosting { return "You have people over. Ask me for a dish that feeds a crowd." }
        if busy { return "It makes the day busy, so meals that day are quick or made ahead." }
        return nil
    }
}
