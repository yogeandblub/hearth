import Foundation

/// Weeks run Monday (0) to Sunday (6), anchored to the real current week.
enum Days {
    static let names = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    static let short = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    static var today: Int { (Calendar.current.component(.weekday, from: .now) + 5) % 7 }

    /// Monday of the current week, at midnight
    static var weekStart: Date {
        Calendar.current.date(byAdding: .day, value: -today, to: Calendar.current.startOfDay(for: .now))!
    }

    static func date(_ week: Week, _ day: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: day + (week == .next ? 7 : 0), to: weekStart)!
    }

    /// Days the user can still change: future days this week, every day next week
    static func isEditable(_ week: Week, _ day: Int) -> Bool { week == .next || day >= today }

    /// "Today", "Thursday", "Next Friday"
    static func label(_ week: Week, _ day: Int) -> String {
        if week == .this && day == today { return "Today" }
        return (week == .next ? "Next " : "") + names[day]
    }

    static func monthDay(_ d: Date) -> String { d.formatted(.dateTime.month(.wide).day()) }
    static func long(_ d: Date) -> String { d.formatted(.dateTime.weekday(.wide).month(.wide).day()) }
}

func money(_ n: Double) -> String {
    let s = String(format: "$%.2f", n)
    return s.hasSuffix(".00") ? String(s.dropLast(3)) : s
}

/// "Limes are", "Coconut milk is"
func isAre(_ name: String) -> String { "\(name) \(name.lowercased().hasSuffix("s") ? "are" : "is")" }

/// "a, b and c"
func andList(_ xs: [String]) -> String {
    xs.count < 2 ? xs.joined() : xs.dropLast().joined(separator: ", ") + " and " + xs.last!
}
