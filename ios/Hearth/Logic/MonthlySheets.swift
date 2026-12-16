import Foundation

/**
 * Grandma's monthly sticker sheets: every month has its own themed sheet of five stickers, earned by
 * what the household does that month (plan, use up, clip, try something new, shop). They keep people
 * coming back month to month; the lifetime sticker book (`Achievements`) is the long game.
 *
 * Stickers earn points (`KitchenProgress.points`), spent on Grandma's secret recipes. Past sheets stay
 * in the book, showing only the stickers that were earned; a month with none doesn't appear.
 *
 * Monthly stickers are `Achievement` values with ids "2026-12:plan", so the same sticker art and
 * detail sheet work for both.
 */
enum MonthlySheets {
    /// "2026-12"
    static func key(_ date: Date = .now) -> String {
        let c = Calendar.current.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", c.year ?? 2026, c.month ?? 1)
    }
    static func date(_ key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: 1))
    }
    static func monthName(_ key: String) -> String {
        date(key)?.formatted(.dateTime.month(.wide).year()) ?? key
    }
    /// Days left in this month, counting today
    static var daysLeft: Int {
        let cal = Calendar.current
        let range = cal.range(of: .day, in: .month, for: .now)!
        return range.count - cal.component(.day, from: .now) + 1
    }

    /// The five things every sheet asks for; only the theme changes month to month
    private static let slots: [(id: String, counter: Achievement.Counter, goal: Int, how: String)] = [
        ("plan", .weeksApproved, 2, "Approve two weeks with Grandma this month"),
        ("use", .usedUp, 4, "Use up four pantry items before they spoil this month"),
        ("clip", .clipped, 3, "Clip three coupons this month"),
        ("new", .swapsAccepted, 1, "Say yes to one of Grandma's swaps this month"),
        ("shop", .basketed, 10, "Put ten groceries in the basket this month"),
    ]

    private struct Theme {
        let title: String
        let fill: StickerArt.Ink, ring: StickerArt.Ink, ink: StickerArt.Ink
        let stickers: [(name: String, symbol: String)] // one per slot, in order
    }

    /// One theme per calendar month (January first)
    private static let themes: [Theme] = [
        Theme(title: "New Year Kitchen", fill: .sky, ring: .banana, ink: .white,
              stickers: [("Fresh Plan", "calendar"), ("Clean Fridge", "refrigerator.fill"), ("Thrifty Start", "tag.fill"), ("New Dish", "sparkles"), ("First Haul", "basket.fill")]),
        Theme(title: "Cozy Winter", fill: .plum, ring: .banana, ink: .white,
              stickers: [("Snow Day Plan", "snowflake"), ("Soup Saver", "cup.and.saucer.fill"), ("Warm Deals", "flame.fill"), ("Sweetheart Dish", "heart.fill"), ("Winter Haul", "cart.fill")]),
        Theme(title: "Spring Greens", fill: .leaf, ring: .banana, ink: .white,
              stickers: [("Spring Plan", "leaf.fill"), ("Garden Saver", "carrot.fill"), ("Lucky Deals", "star.fill"), ("Sprout Dish", "sparkles"), ("Market Basket", "basket.fill")]),
        Theme(title: "April Showers", fill: .sky, ring: .mint, ink: .white,
              stickers: [("Rainy Day Plan", "cloud.rain.fill"), ("Drip Saver", "drop.fill"), ("Puddle Deals", "umbrella.fill"), ("Fresh Dish", "sparkles"), ("Spring Haul", "cart.fill")]),
        Theme(title: "Picnic Season", fill: .banana, ring: .tomato, ink: .tomato,
              stickers: [("Picnic Plan", "sun.max.fill"), ("Basket Saver", "basket.fill"), ("Sunny Deals", "tag.fill"), ("Picnic Dish", "fork.knife"), ("Blanket Haul", "cart.fill")]),
        Theme(title: "Summer Grill", fill: .tangerine, ring: .banana, ink: .white,
              stickers: [("Grill Plan", "flame.fill"), ("Cool Saver", "refrigerator.fill"), ("Hot Deals", "tag.fill"), ("Grill Dish", "frying.pan.fill"), ("Cookout Haul", "cart.fill")]),
        Theme(title: "Berry Patch", fill: .plum, ring: .mint, ink: .white,
              stickers: [("Berry Plan", "calendar"), ("Jam Saver", "drop.fill"), ("Patch Deals", "tag.fill"), ("Berry Dish", "sparkles"), ("Pick-Your-Own", "basket.fill")]),
        Theme(title: "Late Summer", fill: .sun, ring: .sky, ink: .indigo,
              stickers: [("Sunset Plan", "sun.haze.fill"), ("Glut Saver", "carrot.fill"), ("Beach Deals", "umbrella.fill"), ("Breezy Dish", "wind"), ("Market Haul", "cart.fill")]),
        Theme(title: "Back to School", fill: .tomato, ring: .banana, ink: .white,
              stickers: [("Lunchbox Plan", "calendar"), ("Leftover Saver", "takeoutbag.and.cup.and.straw.fill"), ("Thrifty Deals", "tag.fill"), ("Gold Star Dish", "star.fill"), ("School Run Haul", "cart.fill")]),
        Theme(title: "Harvest", fill: .tangerine, ring: .leaf, ink: .white,
              stickers: [("Harvest Plan", "leaf.fill"), ("Root Saver", "carrot.fill"), ("Harvest Deals", "tag.fill"), ("Hearty Dish", "oven.fill"), ("Harvest Haul", "basket.fill")]),
        Theme(title: "Cozy Table", fill: .banana, ring: .tangerine, ink: .indigo,
              stickers: [("Table Plan", "fork.knife"), ("Leftover Saver", "refrigerator.fill"), ("Thankful Deals", "tag.fill"), ("Gathering Dish", "heart.fill"), ("Big Shop", "cart.fill")]),
        Theme(title: "Holiday Kitchen", fill: .leaf, ring: .tomato, ink: .white,
              stickers: [("Holiday Plan", "gift.fill"), ("Cookie Saver", "birthday.cake.fill"), ("Merry Deals", "tag.fill"), ("Festive Dish", "star.fill"), ("Holiday Haul", "bell.fill")]),
    ]

    private static let shapes: [StickerArt.Shape] = [.round, .oval, .tag, .lemon, .tall]

    /// A month's sheet: its theme's title and five stickers
    static func sheet(_ key: String) -> (title: String, stickers: [Achievement]) {
        let month = (date(key).map { Calendar.current.component(.month, from: $0) } ?? 1) - 1
        let t = themes[max(0, min(11, month))]
        let stickers = slots.enumerated().map { i, slot in
            let s = t.stickers[i]
            // The name curves round the ring; long ones keep their first word so nothing clips ("LEFTOVER")
            let arc = s.name.count > 12 ? String(s.name.split(separator: " ").first ?? Substring(s.name)).uppercased() : s.name.uppercased()
            // Alternate fill and ring so a sheet isn't five copies of one colour
            let art = i.isMultiple(of: 2)
                ? StickerArt(shape: shapes[i], fill: t.fill, ring: t.ring, ink: t.ink, symbol: s.symbol, arc: arc, code: "\(slot.goal) · \(key)")
                : StickerArt(shape: shapes[i], fill: t.ring == .white ? .sun : t.ring, ring: t.fill, ink: t.fill, symbol: s.symbol, arc: arc, code: "\(slot.goal) · \(key)")
            return Achievement(id: "\(key):\(slot.id)", title: s.name, how: slot.how, counter: slot.counter, goal: slot.goal, art: art)
        }
        return (t.title, stickers)
    }

    // MARK: Points and Grandma's secret recipes

    static let pointsPerSticker = 20       // a lifetime sticker
    static let pointsPerMonthly = 10       // a monthly sticker
    static let pointsPerFullSheet = 20     // bonus for all five in a month
    static let secretRecipeCost = 50
}

extension KitchenProgress {
    func monthlyCount(_ key: String, _ c: Achievement.Counter) -> Int { monthly?[key]?[c.rawValue] ?? 0 }
    func isMonthlyEarned(_ a: Achievement) -> Bool { sheetEarned?[a.id] != nil }

    /// Months before this one with at least one sticker earned, newest first
    var pastSheets: [String] {
        let now = MonthlySheets.key()
        let months = Set((sheetEarned ?? [:]).keys.compactMap { $0.split(separator: ":").first.map(String.init) })
        return months.filter { $0 < now }.sorted(by: >)
    }
    func earnedStickers(in key: String) -> [Achievement] {
        MonthlySheets.sheet(key).stickers.filter(isMonthlyEarned)
    }

    /// Everything earned, minus what's been spent on secret recipes
    var points: Int {
        let lifetime = earned.count * MonthlySheets.pointsPerSticker
        let monthlyStickers = (sheetEarned ?? [:]).count * MonthlySheets.pointsPerMonthly
        let months = Set((sheetEarned ?? [:]).keys.compactMap { $0.split(separator: ":").first.map(String.init) })
        let full = months.filter { earnedStickers(in: $0).count == 5 }.count * MonthlySheets.pointsPerFullSheet
        return lifetime + monthlyStickers + full - (unlockedSecrets ?? []).count * MonthlySheets.secretRecipeCost
    }

    /// Counts toward this month's sheet; called from `bump`
    mutating func bumpMonthly(_ c: Achievement.Counter, by n: Int, on date: Date = .now) {
        let key = MonthlySheets.key(date)
        var m = monthly ?? [:]
        m[key, default: [:]][c.rawValue, default: 0] += n
        monthly = m
        var e = sheetEarned ?? [:]
        for a in MonthlySheets.sheet(key).stickers where a.counter == c && e[a.id] == nil && monthlyCount(key, c) >= a.goal {
            e[a.id] = date
        }
        sheetEarned = e
    }

    /**
     * Monthly counting arrived after some households had already been busy this month, so their sheet
     * read 0 of 5. Once, credit this month with the lifetime counts, but only when every sticker they've
     * earned is from this month (they started this month), so older activity isn't counted twice.
     */
    mutating func backfillThisMonth() {
        guard monthBackfilled != true else { return }
        monthBackfilled = true
        let start = MonthlySheets.date(MonthlySheets.key()) ?? .now
        guard earned.values.allSatisfy({ $0 >= start }) else { return }
        let key = MonthlySheets.key()
        for (c, n) in counts where n > monthlyCount(key, c) {
            bumpMonthly(c, by: n - monthlyCount(key, c))
        }
    }

    /**
     * Prototype only: a few past months filled in, so the book has history to look through. Some sheets
     * complete, some partial, and one month with nothing (which then doesn't show). Runs once per install.
     */
    mutating func seedPastSheetsForPrototype() {
        guard pastSeeded != true else { return }
        pastSeeded = true
        let cal = Calendar.current
        var e = sheetEarned ?? [:]
        // Months back → which stickers were earned (0 plan, 1 use, 2 clip, 3 new, 4 shop)
        let history: [(back: Int, slots: [Int])] = [(1, [0, 1, 2, 3, 4]), (2, [0, 2, 4]), (3, []), (4, [1, 4]), (5, [0, 1, 2, 4])]
        for h in history {
            guard let d = cal.date(byAdding: .month, value: -h.back, to: .now) else { continue }
            let key = MonthlySheets.key(d)
            let stickers = MonthlySheets.sheet(key).stickers
            for i in h.slots { e[stickers[i].id] = cal.date(byAdding: .day, value: 4 + i * 5, to: MonthlySheets.date(key) ?? d) }
        }
        sheetEarned = e
    }
}
