import Foundation

/**
 * Grandma's achievement stickers. Each one is earned when a counter reaches its goal; the counters
 * go up from real things the household does (approving a week, using up the pantry, clipping coupons).
 * The household picks up to five earned stickers to show around their avatar in Your kitchen.
 */
struct Achievement: Identifiable, Hashable {
    let id: String
    let title: String        // "Use It Up"
    let how: String          // how to earn it, shown on locked stickers
    let counter: Counter
    let goal: Int
    let art: StickerArt

    /// What the app counts. Raw values are stored, so never rename one.
    enum Counter: String, Codable, CaseIterable {
        case weeksApproved, underBudgetWeeks, greenWeeks, usedUp, clipped, photos,
             swapsAccepted, pantryAdded, calendarLinked, basketed, chats
    }
}

/// What's saved: counters, when each sticker was earned, and which ones the household shows off
struct KitchenProgress: Codable, Equatable {
    var counts: [Achievement.Counter: Int] = [:]
    var earned: [String: Date] = [:]
    var featured: [String] = []
    // Monthly sheets (`MonthlySheets`); optional so older saves load
    var monthly: [String: [String: Int]]? = nil // "2026-12" → counter raw value → count
    var sheetEarned: [String: Date]? = nil      // "2026-12:plan" → when
    var unlockedSecrets: [String]? = nil        // Grandma's secret recipes bought with points
    var pastSeeded: Bool? = nil                 // prototype: sample past sheets added once
    var monthBackfilled: Bool? = nil            // activity from before monthly counting, credited once

    static let maxFeatured = 5

    func count(_ c: Achievement.Counter) -> Int { counts[c] ?? 0 }
    func isEarned(_ a: Achievement) -> Bool { earned[a.id] != nil }

    /// The stickers around the avatar: the ones picked, or else the five most recent
    var showcase: [Achievement] {
        let picked = featured.compactMap(Achievements.byId)
        if !picked.isEmpty { return picked }
        return Achievements.all.filter(isEarned).sorted { earned[$0.id]! > earned[$1.id]! }.prefix(Self.maxFeatured).map { $0 }
    }

    /// Adds to a counter and records any sticker it just earned. Returns the new ones.
    @discardableResult
    mutating func bump(_ c: Achievement.Counter, by n: Int = 1) -> [Achievement] {
        counts[c, default: 0] += n
        bumpMonthly(c, by: n)
        let fresh = Achievements.all.filter { $0.counter == c && earned[$0.id] == nil && count(c) >= $0.goal }
        for a in fresh { earned[a.id] = .now }
        return fresh
    }
}

enum Achievements {
    static func byId(_ id: String) -> Achievement? { all.first { $0.id == id } }

    static let all: [Achievement] = [
        Achievement(id: "fresh-start", title: "Fresh Start", how: "Approve your first week with Grandma",
                    counter: .weeksApproved, goal: 1,
                    art: StickerArt(shape: .oval, fill: .banana, ring: .sky, ink: .sky, symbol: "sun.max.fill", arc: "FRESH START", code: "WEEK 1")),
        Achievement(id: "sunday-planner", title: "Sunday Planner", how: "Approve four weeks",
                    counter: .weeksApproved, goal: 4,
                    art: StickerArt(shape: .tall, fill: .sky, ring: .banana, ink: .white, symbol: "calendar", arc: "SUNDAY", code: "4 WEEKS", barcode: true)),
        Achievement(id: "use-it-up", title: "Use It Up", how: "Use up five pantry items before they spoil",
                    counter: .usedUp, goal: 5,
                    art: StickerArt(shape: .lemon, fill: .banana, ring: .leaf, ink: .leaf, symbol: "leaf.fill", arc: "USE IT UP", code: "5 SAVED")),
        Achievement(id: "nothing-wasted", title: "Nothing Wasted", how: "Use up twenty pantry items",
                    counter: .usedUp, goal: 20,
                    art: StickerArt(shape: .round, fill: .leaf, ring: .banana, ink: .white, symbol: "arrow.3.trianglepath", arc: "NOTHING WASTED", code: "20")),
        Achievement(id: "deal-hunter", title: "Deal Hunter", how: "Clip three coupons",
                    counter: .clipped, goal: 3,
                    art: StickerArt(shape: .tag, fill: .tomato, ring: .white, ink: .white, symbol: "tag.fill", arc: "DEAL HUNTER", code: "4011", barcode: true)),
        Achievement(id: "coupon-clipper", title: "Coupon Clipper", how: "Clip fifteen coupons",
                    counter: .clipped, goal: 15,
                    art: StickerArt(shape: .oval, fill: .banana, ring: .tomato, ink: .tomato, symbol: "scissors", arc: "CLIPPER", code: "15 CLIPPED")),
        Achievement(id: "under-budget", title: "Under Budget", how: "Approve a week that costs less than your budget",
                    counter: .underBudgetWeeks, goal: 1,
                    art: StickerArt(shape: .round, fill: .sun, ring: .tangerine, ink: .indigo, symbol: "dollarsign", arc: "UNDER BUDGET", code: "EST. WEEK 1")),
        Achievement(id: "green-week", title: "Green Week", how: "Approve a week with five vegetarian dinners",
                    counter: .greenWeeks, goal: 1,
                    art: StickerArt(shape: .oval, fill: .mint, ring: .banana, ink: .white, symbol: "carrot.fill", arc: "GREEN WEEK", code: "5 DINNERS")),
        Achievement(id: "kitchen-camera", title: "Kitchen Camera", how: "Add your own photo to a recipe",
                    counter: .photos, goal: 1,
                    art: StickerArt(shape: .tall, fill: .white, ring: .plum, ink: .plum, symbol: "camera.fill", arc: "SAY CHEESE", code: "NO. 1")),
        Achievement(id: "try-new", title: "Try Something New", how: "Say yes to three of Grandma's swaps",
                    counter: .swapsAccepted, goal: 3,
                    art: StickerArt(shape: .lemon, fill: .plum, ring: .sun, ink: .white, symbol: "sparkles", arc: "TRY NEW", code: "3 SWAPS")),
        Achievement(id: "stocked-up", title: "Stocked Up", how: "Add ten things to your pantry",
                    counter: .pantryAdded, goal: 10,
                    art: StickerArt(shape: .tag, fill: .sky, ring: .white, ink: .white, symbol: "refrigerator.fill", arc: "STOCKED UP", code: "4409", barcode: true)),
        Achievement(id: "busy-night-hero", title: "Busy Night Hero", how: "Connect your calendar so Grandma can plan around busy nights",
                    counter: .calendarLinked, goal: 1,
                    art: StickerArt(shape: .round, fill: .tangerine, ring: .banana, ink: .white, symbol: "clock.fill", arc: "BUSY NIGHT HERO", code: "5-8 PM")),
        Achievement(id: "full-basket", title: "Full Basket", how: "Check off twenty-five things on your list",
                    counter: .basketed, goal: 25,
                    art: StickerArt(shape: .oval, fill: .leaf, ring: .white, ink: .white, symbol: "basket.fill", arc: "FULL BASKET", code: "25 ITEMS", barcode: true)),
        Achievement(id: "grandmas-favourite", title: "Grandma's Favourite", how: "Send Grandma five messages",
                    counter: .chats, goal: 5,
                    art: StickerArt(shape: .round, fill: .white, ring: .indigo, ink: .indigo, symbol: "heart.fill", arc: "GRANDMA'S FAVOURITE", code: "XOXO")),
    ]

    #if DEBUG
    /// `-stickers YES`: a kitchen that has earned about half the book
    static var sample: KitchenProgress {
        var p = KitchenProgress()
        let counts: [Achievement.Counter: Int] = [.weeksApproved: 2, .usedUp: 7, .clipped: 4, .underBudgetWeeks: 1,
                                                  .photos: 1, .calendarLinked: 1, .swapsAccepted: 1, .basketed: 12, .chats: 5]
        for (i, (c, n)) in counts.sorted(by: { $0.key.rawValue < $1.key.rawValue }).enumerated() {
            for a in p.bump(c, by: n) { p.earned[a.id] = Date.now.addingTimeInterval(Double(-i) * 86_400 * 3) }
        }
        return p
    }
    #endif
}
