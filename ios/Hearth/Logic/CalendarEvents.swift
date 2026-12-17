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
        let title = (e.title ?? "").lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let text = [e.title, e.notes].compactMap { $0 }.joined(separator: "\n").lowercased()
        guard !text.isEmpty, e.free != true else { return Reading() }
        let has = { (phrases: [String]) in
            phrases.contains { phrase in
                text.range(of: #"\b\#(NSRegularExpression.escapedPattern(for: phrase))\b"#, options: .regularExpression) != nil
            }
        }
        var r = Reading()
        r.potluck = has(["potluck", "pot luck", "bring a dish", "bring a side", "bring a dessert", "bring something", "bring food"])
        r.hosting = has(["hosting", "guests", "friends over", "people over", "at ours", "at our place", "at our house", "come over", "coming over"])
        guard !r.hosting, !title.contains("at home") else { return r }
        let hour = Calendar.current.component(.hour, from: e.start)
        // A bare meal word also appears in reminders like "Dinner prep" and "Lunch break".
        let mealOut = #"(?m)^\s*(breakfast|brunch|lunch|dinner|supper) (at (?![0-9]|noon\b|midnight\b)\p{L}|with\b|out\b|reservation\b)|\b(breakfast|brunch|lunch|dinner|supper) (?:is )?(?:catered|provided|included)\b|\bcatered (breakfast|brunch|lunch|dinner|supper)\b"#
        let explicitMeal = text.range(of: mealOut, options: .regularExpression)
            .map { String(text[$0]) } ?? ""
        let reservation = title.range(of: #"^reservation(?: (?:at|for)\b|$)"#, options: .regularExpression) != nil
        let provided = has(["food provided", "meals provided"])
        let namedPotluck = has(["potluck", "pot luck"])
        let dateNight = has(["date night"])
        guard !explicitMeal.isEmpty || reservation || provided || namedPotluck || dateNight else { return r }

        if explicitMeal.contains("breakfast") { r.out = .breakfast }
        else if explicitMeal.contains("lunch") { r.out = .lunch }
        else if explicitMeal.contains("brunch") { r.out = hour < 11 && e.allDay != true ? .breakfast : .lunch }
        else if explicitMeal.contains("dinner") || explicitMeal.contains("supper") || dateNight { r.out = .dinner }
        else if e.allDay != true {
            r.out = hour < 11 ? .breakfast : hour < 15 ? .lunch : hour >= 16 ? .dinner : nil
        }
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
    static func explain(_ e: BusyBlock, busy: Bool, mealIsPlanned: Bool?) -> String? {
        let r = read(e)
        if r.potluck { return "It's a potluck. I can suggest a dish to bring that you have most of." }
        if let slot = r.out {
            let meal = slot.rawValue.lowercased()
            switch mealIsPlanned {
            case true?: return "This looks like eating out. \(slot.rawValue) is still on your plan."
            case false?: return "This looks like eating out. There's no \(meal) on your plan for that day."
            case nil: return "This looks like eating out for \(meal)."
            }
        }
        if r.hosting { return "You have people over. Ask me for a dish that feeds a crowd." }
        if busy { return "This is a busy day, so I look for quick or make-ahead meals." }
        return nil
    }
}
