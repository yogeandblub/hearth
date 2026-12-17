import Foundation
import Observation
import SwiftUI

/**
 * Everything the app knows, shared by every screen and the chat (web: src/state/store.tsx).
 * Saved to one JSON file in Application Support after every change. Recipe photos the user adds are
 * saved as separate JPEG files next to it.
 */
@Observable @MainActor
final class AppStore {
    struct Data: Codable {
        var profile: Profile?
        var weeks: [Week: WeekPlan] = [.this: [], .next: []]
        var weekStart: Date = Days.weekStart // which Monday `weeks[.this]` belongs to
        var nextApproved = false
        var dismissed: [String] = [] // suggestion ids the household said no to
        var list: [String] = [] // items added by hand or from a recipe
        var checked: [String] = [] // list items already in the basket
        var clipped: [String] = [] // deal keys
        var messages: [Message] = []
        var pantry: [PantryItem] = [] // starts empty: a new household has told us nothing yet
        var photos: [String: String] = [:] // recipe id -> photo file name
        var calendar: CalendarSync? // busy times from Google Calendar (or the sample), nil when not connected
        var progress: KitchenProgress? // Grandma's achievement stickers; optional so older saves still load
        var lastChatAt: Date? // when the chat was last used; after a long gap it starts fresh
        var onboarding: OnboardingDraft?
        var grandmaChanges: [PlanChange]? // swaps Grandma made that Plan hasn't shown yet
        var substitutions: [Substitution]? // stand-ins agreed in chat, kept off the grocery list
        var chatContext: String? // where the current chat was opened from ("tab:list", "list:Salmon fillets")
        var purchases: [Purchase]? // shops paid for (the basket checked out)
        var stores: [GroceryStore]? // where they shop, home store first; coupons come from these
        var proposedThisWeek: WeekPlan? // the rest of this week redrafted after the answers changed, waiting for an OK
        var tourStep: Int? // Grandma's welcome tour: the stop she's on, nil when not touring // answers so far, so leaving mid-onboarding picks up where you were
    }

    /// A meal Grandma changed (an accepted suggestion or a chat swap), until Plan has shown it
    struct PlanChange: Codable, Hashable {
        let week: Week
        let day: Int
        let slot: Slot
        let from: String? // the recipe it replaced, nil if the slot was empty
        var to: String
    }

    /// Onboarding in progress: which question, and the answers given so far
    struct OnboardingDraft: Codable {
        var step: Int
        var profile: Profile
    }

    private(set) var data: Data
    var chatOpen = false
    var chatDraft = ""
    private(set) var chatRequestID: UUID?
    var calendarNeedsReconnect = false

    init() {
        data = Self.load() ?? Data()
        Catalog.substitutions = data.substitutions ?? []
        Catalog.shopStores = (data.stores ?? []).map(\.name)
        Catalog.unlockedSecrets = Set(data.progress?.unlockedSecrets ?? [])
        Catalog.people = data.profile?.people
        seedPastSheets()
        rollOverIfNewWeek()
        redraftCopiedNextWeek()
        startFreshChatIfIdle()
    }

    /// Saves from before next week looked at this week can hold an exact copy of it: draft it again, unless approved
    private func redraftCopiedNextWeek() {
        guard let p = data.profile, !data.nextApproved else { return }
        let this = plan(.this), next = plan(.next)
        guard !next.isEmpty, next.map({ $0.map(\.recipeId) }) == this.map({ $0.map(\.recipeId) }) else { return }
        let fresh = Planner(household: Household(profile: p, calendar: data.calendar), pantry: pantryByKey).draftWeek(.next, other: this)
        mutate { $0.weeks[.next] = fresh }
    }

    // MARK: Derived

    /// Something to make ahead, and which meal it's for
    struct PrepTask: Identifiable, Hashable {
        var id: String { "\(week)-\(day)-\(slot.rawValue)-\(recipeId)" }
        let recipeId: String
        let week: Week
        let day: Int
        let slot: Slot
        let tonight: Bool // false: this weekend
        let label: String // "Overnight oats for tomorrow's breakfast"
        let task: String
        let minutes: Int
    }

    /**
     * What to make ahead today. In the evening before: anything that needs a night in the fridge, and on a
     * weekday, a batch dinner for a busy tomorrow. At the weekend (Saturday and Sunday): next week's snacks
     * that keep and the batch dinners for its busy days, so a busy evening only needs warming up.
     */
    var prepToday: [PrepTask] {
        guard let h = household else { return [] }
        let d = Days.today
        var out: [PrepTask] = []
        func name(_ id: String) -> String { (Catalog.recipe(id)?.name ?? id).capitalizedFirst }
        let tomorrow: (week: Week, day: Int) = d < 6 ? (.this, d + 1) : (.next, 0)
        for m in plan(tomorrow.week)[tomorrow.day] {
            guard let p = Catalog.prep[m.recipeId] else { continue }
            let busy = h.busy[tomorrow.week, default: []].contains(tomorrow.day)
            guard p.when == .nightBefore || (busy && p.reheat != nil && d < 5) else { continue }
            out.append(PrepTask(recipeId: m.recipeId, week: tomorrow.week, day: tomorrow.day, slot: m.slot, tonight: true,
                                label: "\(name(m.recipeId)) for tomorrow's \(m.slot.rawValue.lowercased())", task: p.task, minutes: p.minutes))
        }
        if d >= 5 {
            var seen = Set<String>()
            for (day, meals) in plan(.next).enumerated() {
                for m in meals {
                    guard let p = Catalog.prep[m.recipeId], p.when == .weekend, !seen.contains(m.recipeId) else { continue }
                    let busy = h.busy[.next, default: []].contains(day)
                    guard m.slot == .snack || busy else { continue } // a batch dinner on a free evening is just cooked that day
                    seen.insert(m.recipeId)
                    out.append(PrepTask(recipeId: m.recipeId, week: .next, day: day, slot: m.slot, tonight: false,
                                        label: "\(name(m.recipeId)) for \(Days.names[day])'s \(m.slot.rawValue.lowercased())", task: p.task, minutes: p.minutes))
                }
            }
        }
        return out
    }

    var profile: Profile? { data.profile }
    var household: Household? { data.profile.map { Household(profile: $0, calendar: data.calendar) } }
    var pantryByKey: [String: PantryItem] { Dictionary(data.pantry.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a }) }
    var planner: Planner? { household.map { Planner(household: $0, pantry: pantryByKey) } }

    func plan(_ week: Week) -> WeekPlan {
        let p = data.weeks[week] ?? []
        return p.count == 7 ? p : p + Array(repeating: [], count: max(0, 7 - p.count))
    }

    /// Grandma's suggestions, recomputed from today's state, minus the ones already declined
    var approvals: [Approval] {
        planner?.suggestions(data.weeks, clipped: data.clipped).filter { !data.dismissed.contains($0.id) } ?? []
    }
    /// Grandma's asks that change the plan: these live on Today
    var planApprovals: [Approval] { approvals.filter { $0.clip == nil } }
    // Coupons aren't asks: each sits under its grocery on the List, one tap to clip

    var groceries: (sections: [Planner.ListSection], all: [Planner.ListItem], cost: Double, saved: Double)? {
        // Substitutions are already in the recipes (`Catalog.adapted`), so the list follows them by itself
        planner?.groceryList(data.weeks, nextApproved: data.nextApproved, manual: data.list)
    }

    /**
     * Grandma and the household settled on a stand-in. The recipe changes to use it (`Catalog.adapted`),
     * so the replaced ingredient leaves the list. Already have it: it goes in the pantry, so the recipe
     * shows it at home. Need to buy it: it joins the list like any missing ingredient.
     */
    func substitute(_ ingredient: String, with name: String, recipes: [String], needToBuy: Bool) -> Bool {
        guard let planner else { return false }
        let planned = Set(Week.allCases.flatMap { plan($0).flatMap { $0 }.map(\.recipeId) })
        let affected = Catalog.recipes.filter { recipe in
            planned.contains(recipe.id) && (recipes.isEmpty || recipes.contains(recipe.id))
                && recipe.ingredients.contains { $0.key == ingredient }
        }
        guard !affected.isEmpty else { return false }

        let hasStrictRestrictions = !(planner.profile.allergies ?? []).isEmpty
            || !Diets.blocked(planner.profile.diet).isEmpty || planner.profile.diet == "other"
        let matched = Catalog.ingredientKey(matching: name, exact: hasStrictRestrictions)
        guard !hasStrictRestrictions || matched != nil else { return false }
        var sub = Substitution(ingredient: ingredient, with: name, recipes: recipes, key: matched)
        sub.key = sub.substituteKey
        guard sub.substituteKey != ingredient,
              !planner.blockedFoods.contains(sub.substituteKey) else { return false }
        let updated = (data.substitutions ?? []).filter { $0.ingredient != ingredient } + [sub]
        guard affected.allSatisfy({ !planner.avoided(Catalog.substituted($0, using: updated)) }) else { return false }

        mutate { d in
            d.substitutions = updated
            if !needToBuy, let key = sub.key, !d.pantry.contains(where: { $0.key == key }) {
                let expires = Catalog.shelfLife(key).map { Calendar.current.date(byAdding: .day, value: $0, to: .now)! }
                d.pantry.append(PantryItem(key: key, name: name.capitalizedFirst, expires: expires))
                sub.addedToList = "pantry" // remembered so Undo takes it back out
                d.substitutions = (d.substitutions ?? []).filter { $0.ingredient != ingredient } + [sub]
            }
        }
        return true
    }

    func undoSubstitution(_ ingredient: String) {
        mutate { d in
            guard let sub = d.substitutions?.first(where: { $0.ingredient == ingredient }) else { return }
            d.substitutions?.removeAll { $0.ingredient == ingredient }
            if sub.addedToList == "pantry", let key = sub.key { d.pantry.removeAll { $0.key == key } }
            else if let added = sub.addedToList { d.list.removeAll { $0 == added } }
            if d.substitutions?.isEmpty == true { d.substitutions = nil }
        }
    }

    // MARK: Shopping: the basket, then paying

    /**
     * Paid for what's in the basket. For the prototype this is a button on the List; a real app could
     * read a receipt or a store order. Each item goes into the pantry with how long it keeps, so recipes
     * show it at home and Grandma cooks what spoils first; the spend counts toward this week's budget.
     */
    func checkout() {
        guard let list = groceries else { return }
        let bought = list.all.filter { data.checked.contains($0.name) }
        guard !bought.isEmpty else { return }
        let saving = { (i: Planner.ListItem) in i.dealKey.map { self.data.clipped.contains($0) } == true ? i.save : 0 }
        let total = bought.reduce(0) { $0 + max(0, ($1.price ?? 0) - saving($1)) }
        let saved = bought.reduce(0) { $0 + saving($1) }
        mutate { d in
            for item in bought {
                let key = item.key ?? Catalog.ingredientKey(matching: item.name) ?? item.name.lowercased().replacingOccurrences(of: " ", with: "-")
                let expires = Catalog.shelfLife(key).map { Calendar.current.date(byAdding: .day, value: $0, to: .now)! }
                d.pantry.removeAll { $0.key == key }
                d.pantry.append(PantryItem(key: key, name: item.name, expires: expires))
                d.checked.removeAll { $0 == item.name }
                d.list.removeAll { $0 == item.name }
            }
            d.purchases = (d.purchases ?? []) + [Purchase(date: .now, items: bought.map(\.name), total: total, saved: saved)]
            d.bump(.pantryAdded)
        }
    }

    /// What's been paid for this week
    var spentThisWeek: Double {
        (data.purchases ?? []).filter { $0.date >= data.weekStart }.reduce(0) { $0 + $1.total }
    }


    /// Spent this week: what's been put in the basket on the List, after coupons. Nothing until you shop.
    /// Spent toward this week's budget: what's been paid for (the basket counts once it's checked out)
    var spent: Double { spentThisWeek }

    var useSoon: [PantryItem] {
        data.pantry.filter(\.useSoon).sorted { ($0.daysLeft ?? 99) < ($1.daysLeft ?? 99) }
    }

    // MARK: Household

    /// Saves onboarding answers as they're given (first run only; changing answers later isn't a draft)
    func saveOnboardingDraft(step: Int, profile: Profile) {
        guard data.profile == nil else { return }
        mutate { $0.onboarding = OnboardingDraft(step: step, profile: profile) }
    }

    /// `pantry` fills the pantry too: only the debug sample household (`-sample YES`) comes with one
    func finishOnboarding(_ profile: Profile, pantry: [PantryItem]? = nil) {
        let firstTime = data.profile == nil // changing answers later doesn't replay the tour
        if let pantry { data.pantry = pantry }
        let p = Planner(household: Household(profile: profile, calendar: data.calendar), pantry: pantryByKey)
        mutate { d in
            d.profile = profile
            d.onboarding = nil
            if firstTime { d.tourStep = 0 }
            let this = p.draftWeek(.this, fromDay: Days.today, keep: d.weeks[.this] ?? [])
            d.weeks = [.this: this, .next: p.draftWeek(.next, other: this)]
            d.weekStart = Days.weekStart
            d.nextApproved = false
            d.dismissed = []
        }
    }

    /// Learning about the household redrafts next week, unless it's already approved
    /// Changes the household and returns how to take it back (nil when there's no household yet)
    @discardableResult
    func updateProfile(_ change: (inout Profile) -> Void) -> ProfileUndo? {
        guard let before = data.profile else { return nil }
        var p = before
        change(&p)
        if before != p { applyProfile(p) }
        return ProfileUndo(before: before, after: p)
    }

    func undoProfileChange(_ undo: ProfileUndo) {
        guard var p = data.profile else { return }
        undo.revert(&p)
        applyProfile(p)
    }

    /**
     * The household changed (in chat or Change answers). Next week is redrafted unless approved. This week
     * is never changed silently: if the rest of it would plan differently now (a new diet, an allergy, busy
     * nights), the redraft waits on Today for an OK (`proposedThisWeek`).
     */
    private func applyProfile(_ p: Profile) {
        let planner = Planner(household: Household(profile: p, calendar: data.calendar), pantry: pantryByKey)
        let current = plan(.this)
        let next = data.nextApproved ? nil : planner.draftWeek(.next, other: current)
        let redraft = planner.draftWeek(.this, fromDay: Days.today, keep: current)
        let changes = (Days.today..<7).contains { current[$0] != redraft[$0] }
        // Only meals that no longer fit force a proposal; a taste change alone waits for next week
        let unfit = (Days.today..<7).contains { d in current[d].contains { m in Catalog.recipe(m.recipeId).map(planner.avoided) ?? false } }
        let mealsChanged = p.meals != data.profile?.meals || p.busyDays != data.profile?.busyDays || p.busyMinutes != data.profile?.busyMinutes
        mutate { d in
            d.profile = p
            if let next { d.weeks[.next] = next }
            d.proposedThisWeek = changes && (unfit || mealsChanged) ? redraft : nil
        }
    }

    /// The household said yes to the redrafted rest of this week
    func acceptProposedWeek(_ accept: Bool) {
        mutate { d in
            if accept, let p = d.proposedThisWeek { d.weeks[.this] = p }
            d.proposedThisWeek = nil
        }
    }

    /// Change answers (Your kitchen): the household's answers, without onboarding, the tour or a chat message
    @discardableResult
    func changeAnswers(_ p: Profile) -> ProfileUndo? { updateProfile { $0 = p } }

    // MARK: Calendar

    func hasPlannedMeal(_ slot: Slot, on date: Date) -> Bool? {
        guard profile != nil, let at = EventRead.place(date) else { return nil }
        return plan(at.week)[at.day].contains { $0.slot == slot }
    }

    func calendarExplanation(for event: BusyBlock) -> String? {
        let busy = event.takesTime && EventRead.place(event.start).map {
            household?.busy[$0.week]?.contains($0.day) == true
        } == true
        let mealOnPlan = EventRead.read(event).out.flatMap { hasPlannedMeal($0, on: event.start) }
        return EventRead.explain(event, busy: busy, mealIsPlanned: mealOnPlan)
    }

    /// A new calendar reading (or nil to disconnect). Busy nights change, so next week is redrafted
    /// unless it's already approved; this week's busy nights surface as suggestions on Today.
    func syncCalendar(_ calendar: CalendarSync?) {
        let next = data.nextApproved ? nil : data.profile.map {
            Planner(household: Household(profile: $0, calendar: calendar), pantry: pantryByKey).draftWeek(.next, other: plan(.this))
        }
        mutate { d in
            if calendar != nil && d.progress?.count(.calendarLinked) ?? 0 == 0 { d.bump(.calendarLinked) }
            d.calendar = calendar
            if let next { d.weeks[.next] = next }
        }
    }

    /// Re-reads Google Calendar when the last sync is older than `maxAge`. Quiet on failure: the last reading stays.
    func refreshCalendar(maxAge: TimeInterval = 30 * 60) async {
        guard let c = data.calendar, c.source == .google, Date.now.timeIntervalSince(c.syncedAt) > maxAge else { return }
        do {
            let blocks = try await GoogleCalendar.fetchBusy()
            syncCalendar(CalendarSync(source: .google, blocks: blocks, syncedAt: .now))
        } catch CalendarError.signedOut {
            calendarNeedsReconnect = true
        } catch {}
    }

    // MARK: Plan

    /// Re-check a chat card against its original slot and the current household before applying it.
    func chatSwapProblem(_ week: Week, _ day: Int, _ slot: Slot, _ recipeId: String, expected: SwapSnapshot?) -> String? {
        guard (0..<7).contains(day), Days.isEditable(week, day),
              let expected, expected.weekStart == Days.weekStart, expected.weekStart == data.weekStart,
              plan(week)[day].first(where: { $0.slot == slot })?.recipeId == expected.recipeId else {
            return "This meal has changed. Ask Grandma for a fresh swap."
        }
        guard let planner, Catalog.recipes.contains(where: { $0.id == recipeId }),
              let recipe = Catalog.recipe(recipeId), Planner.fits(recipe, slot), !planner.avoided(recipe),
              expected.recipeId != recipeId else {
            return "This recipe no longer fits this meal or your household. Ask Grandma for another."
        }
        return nil
    }

    func grandmaSwap(_ week: Week, _ day: Int, _ slot: Slot, _ recipeId: String, expected: SwapSnapshot?) -> Bool {
        guard chatSwapProblem(week, day, slot, recipeId, expected: expected) == nil else { return false }
        let change = planChange(Approval.Effect(week: week, day: day, slot: slot, recipeId: recipeId))
        let updated = Self.place(plan(week), day, slot, recipeId)
        mutate { d in d.weeks[week] = updated; Self.note(change, in: &d) }
        return true
    }

    var grandmaChanges: [PlanChange] { data.grandmaChanges ?? [] }
    func clearGrandmaChanges() { if !grandmaChanges.isEmpty { mutate { $0.grandmaChanges = nil } } }

    private func planChange(_ e: Approval.Effect) -> PlanChange {
        PlanChange(week: e.week, day: e.day, slot: e.slot, from: plan(e.week)[e.day].first { $0.slot == e.slot }?.recipeId, to: e.recipeId)
    }

    /// One mark per meal: a second swap of the same meal keeps what it was originally
    private static func note(_ c: PlanChange, in d: inout Data) {
        var list = d.grandmaChanges ?? []
        if let i = list.firstIndex(where: { $0.week == c.week && $0.day == c.day && $0.slot == c.slot }) {
            list[i].to = c.to
            if list[i].from == c.to { list.remove(at: i) }
        } else if c.from != c.to {
            list.append(c)
        }
        d.grandmaChanges = list.isEmpty ? nil : list
    }

    func setMeal(_ week: Week, _ day: Int, _ slot: Slot, _ recipeId: String) {
        let updated = Self.place(plan(week), day, slot, recipeId)
        mutate { d in d.weeks[week] = updated }
    }

    func approveNext() {
        let next = plan(.next)
        let cost = planner?.weekGroceries(next).cost ?? 0
        let underBudget = profile.map { cost > 0 && cost <= Double($0.budget) } ?? false
        let greenDinners = next.flatMap { $0 }.filter { $0.slot == .dinner && Catalog.recipe($0.recipeId)?.tags.contains("vegetarian") == true }.count
        mutate { d in
            d.nextApproved = true
            d.bump(.weeksApproved)
            if underBudget { d.bump(.underBudgetWeeks) }
            if greenDinners >= 5 { d.bump(.greenWeeks) }
        }
    }

    // MARK: Stickers

    #if DEBUG
    func debugSetProgress(_ p: KitchenProgress) { mutate { $0.progress = p } }
    #endif

    var progress: KitchenProgress { data.progress ?? KitchenProgress() }

    /// Show or hide an earned sticker around the avatar. Returns false when five are already up.
    @discardableResult
    func toggleFeatured(_ a: Achievement) -> Bool {
        var p = progress
        if p.featured.isEmpty { p.featured = p.showcase.map(\.id) } // start from what's showing now
        if let i = p.featured.firstIndex(of: a.id) { p.featured.remove(at: i) }
        else if p.isEarned(a) && p.featured.count < KitchenProgress.maxFeatured { p.featured.append(a.id) }
        else { return false }
        mutate { $0.progress = p }
        return true
    }

    func resolve(_ a: Approval, accepted: Bool) {
        let updated = a.effect.map { e in (e.week, Self.place(plan(e.week), e.day, e.slot, e.recipeId)) }
        let change = accepted ? a.effect.flatMap { $0.recipeId.isEmpty ? nil : planChange($0) } : nil // taking a meal off isn't a swap
        mutate { d in
            if !accepted { d.dismissed.append(a.id); return }
            d.bump(.swapsAccepted)
            if let (week, plan) = updated { d.weeks[week] = plan }
            if let change { Self.note(change, in: &d) }
            if let c = a.clip, !d.clipped.contains(c) { d.clipped.append(c) }
            d.dismissed.append(a.id)
        }
    }

    private static func place(_ plan: WeekPlan, _ day: Int, _ slot: Slot, _ recipeId: String) -> WeekPlan {
        var plan = plan
        var meals = plan[day].filter { $0.slot != slot }
        if !recipeId.isEmpty { meals.append(PlannedMeal(slot: slot, recipeId: recipeId)) } // empty: the meal comes off
        plan[day] = meals.sorted { Slot.allCases.firstIndex(of: $0.slot)! < Slot.allCases.firstIndex(of: $1.slot)! }
        return plan
    }

    // MARK: List and coupons

    func addToList(_ items: [String]) {
        mutate { d in for i in items where !d.list.contains(i) { d.list.append(i) } }
    }
    func removeFromList(_ item: String) { mutate { d in d.list.removeAll { $0 == item }; d.checked.removeAll { $0 == item } } }
    func putInBasket(_ item: Planner.ListItem) {
        guard !data.checked.contains(item.name) else { return }
        mutate { d in
            d.checked.append(item.name)
            d.bump(.basketed)
            if let key = item.dealKey, !d.clipped.contains(key) {
                d.clipped.append(key)
                d.bump(.clipped)
            }
        }
    }

    func returnFromBasket(_ name: String) {
        guard data.checked.contains(name) else { return }
        mutate { $0.checked.removeAll { $0 == name } }
    }

    // MARK: Pantry

    func addPantryItem(name: String, daysLeft: Int?) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        // Match a known ingredient key when the name fits one, so recipes see it as "at home"
        let known = Catalog.recipes.flatMap(\.ingredients).first { $0.name.lowercased() == trimmed.lowercased() || $0.key == trimmed.lowercased() }
        let key = known?.key ?? trimmed.lowercased().replacingOccurrences(of: " ", with: "-")
        let expires = daysLeft.map { Calendar.current.date(byAdding: .day, value: $0, to: .now)! }
        mutate { d in
            d.pantry.removeAll { $0.key == key }
            d.pantry.append(PantryItem(key: key, name: trimmed, expires: expires))
            d.bump(.pantryAdded)
        }
    }
    func usedUp(_ item: PantryItem) { mutate { d in d.pantry.removeAll { $0.key == item.key }; d.bump(.usedUp) } }

    // MARK: Photos

    /// The household's own photo first, then the sample photo shipped with the app, else none (the illustration)
    func photo(for recipeId: String) -> PhotoSource {
        if let file = data.photos[recipeId], let bytes = try? Foundation.Data(contentsOf: Self.dir.appending(path: file)) { return .mine(bytes) }
        // A substitution that changes what the dish is (salmon to tofu) means the sample photo would show
        // the wrong food: fall back to the recipe's colour and symbol
        let original = Catalog.recipes.first { $0.id == recipeId }
        if let original, Catalog.substitutions.contains(where: { $0.covers(recipeId) && original.tags.contains($0.ingredient) }) { return .none }
        let bundled = "recipe-\(recipeId)"
        return UIImage(named: bundled) != nil ? .bundled(bundled) : .none
    }
    func setPhoto(_ source: PhotoSource, for recipeId: String) {
        guard case .mine(let bytes) = source else { return }
        // Store a smaller JPEG: phone photos are several megabytes and the app never shows them full size
        let jpeg = UIImage(data: bytes).flatMap { $0.preparingThumbnail(of: CGSize(width: 1200, height: 1200 * $0.size.height / max($0.size.width, 1))) }?.jpegData(compressionQuality: 0.8) ?? bytes
        let file = "photo-\(recipeId).jpg"
        try? jpeg.write(to: Self.dir.appending(path: file))
        mutate { $0.photos[recipeId] = file; $0.bump(.photos) }
    }

    // MARK: Chat

    /// The chat is a conversation, not an archive: after this long away it starts over. What Grandma
    /// learns is saved to the household profile, so she still remembers you; the old messages don't.
    static let chatIdleReset: TimeInterval = 30 * 60
    /// Even within one conversation, only the most recent messages are kept
    static let chatMaxMessages = 40

    func startFreshChatIfIdle(_ now: Date = .now) {
        if let last = data.lastChatAt, now.timeIntervalSince(last) < Self.chatIdleReset { return }
        guard !data.messages.isEmpty else { return }
        chatRequestID = nil
        mutate { $0.messages = []; $0.lastChatAt = nil }
    }

    func setTourStep(_ step: Int?) { mutate { $0.tourStep = step } }

    /**
     * Opens chat from somewhere in the app. Each place has its own conversation: opened from a different
     * page (or a different item) than last time, the old messages clear and Grandma starts fresh, with a
     * hello and chips for that page. Coming back to the same place picks up where you left off.
     */
    func openChat(_ draft: String = "", from context: String) {
        if context != data.chatContext {
            chatRequestID = nil
            mutate { d in
                d.messages = []
                d.chatContext = context
            }
        }
        chatDraft = draft
        chatOpen = true
    }
    /// The household picked where it shops. Coupons move to those stores, and Grandma's card says it's done.
    func setStores(_ stores: [GroceryStore]) {
        mutate { d in
            d.stores = stores.isEmpty ? nil : stores
            for i in d.messages.indices {
                d.messages[i].cards = d.messages[i].cards.map { if case .findStores = $0 { return .findStores(done: !stores.isEmpty) }; return $0 }
            }
        }
    }

    /// After the tour: only a diet of "Other" needs a follow-up question. Stores are asked for on the List.
    func afterTour() {
        guard data.profile?.diet == "other" else { return }
        openChat(from: "welcome")
        push(Message(from: .agent, text: "You said you follow a diet. Tell me about it, so I only plan what you eat.",
                     replies: ["Halal", "Kosher", "Gluten-free", "Low-carb"]))
    }

    func beginChatRequest(_ message: Message) {
        chatRequestID = message.id
        push(message)
    }

    func finishChatRequest(_ id: UUID) {
        if chatRequestID == id { chatRequestID = nil }
    }

    /// Attach swap snapshots and apply tool changes only while the original conversation owns the request.
    func completeChatRequest(_ id: UUID, reply: GrandmaAgent.Reply, weekStart: Date, plans: [Week: WeekPlan]) {
        guard chatRequestID == id else { return }
        finishChatRequest(id)
        var message = reply.message
        message.cards = message.cards.compactMap { card in
            if case .learned = card { return nil }
            guard case let .swap(id, week, day, slot, note, done, _) = card else { return card }
            guard (0..<7).contains(day) else { return nil }
            let plan = plans[week] ?? []
            let previous = plan.indices.contains(day) ? plan[day].first { $0.slot == slot }?.recipeId : nil
            return .swap(recipeId: id, week: week, day: day, slot: slot, note: note, done: done,
                         expected: SwapSnapshot(weekStart: weekStart, recipeId: previous))
        }
        if let change = reply.learned, let undo = updateProfile(change) {
            if !undo.isEmpty { message.cards.append(.saved(facts: undo.facts, undo: undo, undone: false)) }
            let addedDislikes = undo.addedDislikes ?? []
            if !addedDislikes.isEmpty {
                let foods = andList(addedDislikes.map { $0.replacingOccurrences(of: "-", with: " ").lowercased() })
                let confirmation: String
                if data.nextApproved {
                    if data.proposedThisWeek != nil {
                        confirmation = "I'll remember you don't like \(foods) and keep it out of future plans. Next week is already approved, so I haven't changed it. A change for this week is waiting for your OK on Today."
                    } else {
                        confirmation = "I'll remember you don't like \(foods) and keep it out of future plans. Next week is already approved, so I haven't changed it."
                    }
                } else if data.proposedThisWeek != nil {
                    confirmation = "Next week's plan now leaves out \(foods), and I'll remember you don't like it. A change for this week is waiting for your OK on Today."
                } else {
                    confirmation = "I've updated next week's plan to leave out \(foods), and I'll remember you don't like it."
                }
                let text = message.text.lowercased()
                let planStatusConfirmed = data.nextApproved ? text.contains("approved")
                    : data.proposedThisWeek != nil ? (text.contains("today") || text.contains("approval") || text.contains("your ok"))
                    : (text.contains("updated") || text.contains("redrafted") || text.contains("plan now"))
                let alreadyConfirmed = text.contains("remember") && planStatusConfirmed && addedDislikes.allSatisfy {
                    text.contains($0.lowercased()) || text.contains($0.replacingOccurrences(of: "-", with: " ").lowercased())
                }
                if !alreadyConfirmed { message.text = message.text.trimmingCharacters(in: .whitespacesAndNewlines) + " " + confirmation }
            }
        }
        var refusedSwap = false
        for swap in reply.ingredientSwaps {
            if substitute(swap.ingredient, with: swap.name, recipes: swap.recipes, needToBuy: swap.needToBuy) {
                message.cards.append(.substituted(ingredient: swap.ingredient, with: swap.name, added: swap.needToBuy, undone: false))
            } else {
                refusedSwap = true
            }
        }
        if refusedSwap {
            message.text = "I couldn't apply one or more substitutions to your current plan and household. Ask me for another option."
            message.replies = nil
        }
        push(message)
    }

    func push(_ m: Message) {
        mutate { d in
            d.messages.append(m)
            d.messages = Array(d.messages.suffix(Self.chatMaxMessages))
            d.lastChatAt = .now
            if m.from == .you { d.bump(.chats) }
        }
    }
    func markCardDone(_ messageId: UUID, _ index: Int) {
        mutate { d in
            guard let m = d.messages.firstIndex(where: { $0.id == messageId }), index < d.messages[m].cards.count else { return }
            switch d.messages[m].cards[index] {
            case let .swap(id, w, day, slot, note, _, expected): d.messages[m].cards[index] = .swap(recipeId: id, week: w, day: day, slot: slot, note: note, done: true, expected: expected)
            case .approveWeek: d.messages[m].cards[index] = .approveWeek(done: true)
            case let .listAdd(items, _): d.messages[m].cards[index] = .listAdd(items: items, done: true)
            case let .saved(f, u, _): d.messages[m].cards[index] = .saved(facts: f, undo: u, undone: true)
            case let .substituted(i, w, a, _): d.messages[m].cards[index] = .substituted(ingredient: i, with: w, added: a, undone: true)
            default: break
            }
        }
    }

    func reset() {
        chatRequestID = nil
        if data.calendar?.source == .google { Task { await GoogleCalendar.disconnect() } }
        for file in data.photos.values { try? FileManager.default.removeItem(at: Self.dir.appending(path: file)) }
        mutate { $0 = Data() }
        seedPastSheets()
    }

    /// Prototype: sample past monthly sheets, once per install, so the sticker book has history
    private func seedPastSheets() {
        guard data.progress?.pastSeeded != true || data.progress?.monthBackfilled != true else { return }
        var p = progress
        p.seedPastSheetsForPrototype()
        p.backfillThisMonth()
        mutate { $0.progress = p }
    }

    /// Spend points on one of Grandma's secret recipes; it joins the recipe book. False when short of points.
    @discardableResult
    func unlockSecret(_ id: String) -> Bool {
        var p = progress
        guard p.points >= MonthlySheets.secretRecipeCost, !(p.unlockedSecrets ?? []).contains(id) else { return false }
        p.unlockedSecrets = (p.unlockedSecrets ?? []) + [id]
        mutate { $0.progress = p }
        return true
    }

    // MARK: Weeks roll over

    /// When a new week has started, last week's "next" becomes this week, and a new next week is drafted
    private func rollOverIfNewWeek() {
        let now = Days.weekStart
        guard data.weekStart < now else { return }
        let weeksPassed = Calendar.current.dateComponents([.day], from: data.weekStart, to: now).day! / 7
        let pantry = pantryByKey
        mutate { d in
            d.weeks[.this] = weeksPassed == 1 ? (d.weeks[.next] ?? []) : []
            d.proposedThisWeek = nil
            d.weeks[.next] = []
            d.weekStart = now
            d.nextApproved = false
            d.dismissed = []
            d.grandmaChanges = nil // the days they pointed at have moved
            d.substitutions = nil // agreed for that week's meals
            if let p = d.profile {
                let planner = Planner(household: Household(profile: p, calendar: d.calendar), pantry: pantry)
                if (d.weeks[.this] ?? []).isEmpty { d.weeks[.this] = planner.draftWeek(.this) }
                d.weeks[.next] = planner.draftWeek(.next, other: d.weeks[.this] ?? [])
            }
        }
    }

    // MARK: Saving

    private func mutate(_ change: (inout Data) -> Void) {
        change(&data)
        pruneSubstitutions()
        Catalog.substitutions = data.substitutions ?? []
        Catalog.shopStores = (data.stores ?? []).map(\.name)
        Catalog.unlockedSecrets = Set(data.progress?.unlockedSecrets ?? [])
        Catalog.people = data.profile?.people
        save()
    }

    /// A substitution for meals that are no longer planned has nothing left to do
    private func pruneSubstitutions() {
        guard let subs = data.substitutions, !subs.isEmpty else { return }
        let planned = Set([Week.this, .next].flatMap { (data.weeks[$0] ?? []).flatMap { $0 }.map(\.recipeId) })
        let kept = subs.filter { $0.recipes.isEmpty || $0.recipes.contains(where: planned.contains) }
        if kept.count != subs.count { data.substitutions = kept.isEmpty ? nil : kept }
    }

    private static var dir: URL {
        let url = URL.applicationSupportDirectory.appending(path: "Hearth")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    private static var file: URL { dir.appending(path: "hearth-v1.json") }

    private static func load() -> Data? {
        guard let bytes = try? Foundation.Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Data.self, from: bytes)
    }
    private func save() {
        if let bytes = try? JSONEncoder().encode(data) { try? bytes.write(to: Self.file, options: .atomic) }
    }
}

extension AppStore.Data {
    /// Count something the household did, for Grandma's stickers
    mutating func bump(_ c: Achievement.Counter) {
        var p = progress ?? KitchenProgress()
        p.bump(c)
        progress = p
    }
}
