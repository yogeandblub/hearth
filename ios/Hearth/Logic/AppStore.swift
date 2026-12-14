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
        var pantry: [PantryItem] = Catalog.samplePantry()
        var photos: [String: String] = [:] // recipe id -> photo file name
    }

    private(set) var data: Data
    var chatOpen = false
    var chatDraft = ""

    init() {
        data = Self.load() ?? Data()
        rollOverIfNewWeek()
    }

    // MARK: Derived

    var profile: Profile? { data.profile }
    var household: Household? { data.profile.map(Household.init) }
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

    var groceries: (sections: [Planner.ListSection], all: [Planner.ListItem], cost: Double, saved: Double)? {
        planner?.groceryList(data.weeks, nextApproved: data.nextApproved, manual: data.list)
    }

    var useSoon: [PantryItem] {
        data.pantry.filter(\.useSoon).sorted { ($0.daysLeft ?? 99) < ($1.daysLeft ?? 99) }
    }

    // MARK: Household

    func finishOnboarding(_ profile: Profile) {
        let p = Planner(household: Household(profile: profile), pantry: pantryByKey)
        mutate { d in
            d.profile = profile
            d.weeks = [.this: p.draftWeek(.this, fromDay: Days.today, keep: d.weeks[.this] ?? []), .next: p.draftWeek(.next)]
            d.weekStart = Days.weekStart
            d.nextApproved = false
            d.dismissed = []
            d.messages.append(Message(from: .agent, text: profile.likes.isEmpty
                ? "Your first week is drafted from the basics. Now tell me about your cooking: what do you love to eat?"
                : "Your week is planned. Ask me for a swap, something quick, or what to buy."))
        }
    }

    /// Learning about the household redrafts next week, unless it's already approved
    func updateProfile(_ change: (inout Profile) -> Void) {
        guard var p = data.profile else { return }
        change(&p)
        let next = data.nextApproved ? nil : Planner(household: Household(profile: p), pantry: pantryByKey).draftWeek(.next)
        mutate { d in
            d.profile = p
            if let next { d.weeks[.next] = next }
        }
    }

    // MARK: Plan

    func setMeal(_ week: Week, _ day: Int, _ slot: Slot, _ recipeId: String) {
        let updated = Self.place(plan(week), day, slot, recipeId)
        mutate { d in d.weeks[week] = updated }
    }

    func approveNext() { mutate { $0.nextApproved = true } }

    func resolve(_ a: Approval, accepted: Bool) {
        let updated = a.effect.map { e in (e.week, Self.place(plan(e.week), e.day, e.slot, e.recipeId)) }
        mutate { d in
            if !accepted { d.dismissed.append(a.id); return }
            if let (week, plan) = updated { d.weeks[week] = plan }
            if let c = a.clip, !d.clipped.contains(c) { d.clipped.append(c) }
            d.dismissed.append(a.id)
        }
    }

    private static func place(_ plan: WeekPlan, _ day: Int, _ slot: Slot, _ recipeId: String) -> WeekPlan {
        var plan = plan
        var meals = plan[day].filter { $0.slot != slot }
        meals.append(PlannedMeal(slot: slot, recipeId: recipeId))
        plan[day] = meals.sorted { Slot.allCases.firstIndex(of: $0.slot)! < Slot.allCases.firstIndex(of: $1.slot)! }
        return plan
    }

    // MARK: List and coupons

    func addToList(_ items: [String]) {
        mutate { d in for i in items where !d.list.contains(i) { d.list.append(i) } }
    }
    func removeFromList(_ item: String) { mutate { d in d.list.removeAll { $0 == item }; d.checked.removeAll { $0 == item } } }
    func toggleChecked(_ item: String) {
        mutate { d in if d.checked.contains(item) { d.checked.removeAll { $0 == item } } else { d.checked.append(item) } }
    }
    func clip(_ key: String) { mutate { d in if !d.clipped.contains(key) { d.clipped.append(key) } } }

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
        }
    }
    func usedUp(_ item: PantryItem) { mutate { d in d.pantry.removeAll { $0.key == item.key } } }

    // MARK: Photos

    func photo(for recipeId: String) -> PhotoSource {
        guard let file = data.photos[recipeId], let bytes = try? Foundation.Data(contentsOf: Self.dir.appending(path: file)) else { return .none }
        return .mine(bytes)
    }
    func setPhoto(_ source: PhotoSource, for recipeId: String) {
        guard case .mine(let bytes) = source else { return }
        // Store a smaller JPEG: phone photos are several megabytes and the app never shows them full size
        let jpeg = UIImage(data: bytes).flatMap { $0.preparingThumbnail(of: CGSize(width: 1200, height: 1200 * $0.size.height / max($0.size.width, 1))) }?.jpegData(compressionQuality: 0.8) ?? bytes
        let file = "photo-\(recipeId).jpg"
        try? jpeg.write(to: Self.dir.appending(path: file))
        mutate { $0.photos[recipeId] = file }
    }

    // MARK: Chat

    func openChat(_ draft: String = "") { chatDraft = draft; chatOpen = true }
    func push(_ m: Message) { mutate { $0.messages.append(m) } }
    func markCardDone(_ messageId: UUID, _ index: Int) {
        mutate { d in
            guard let m = d.messages.firstIndex(where: { $0.id == messageId }), index < d.messages[m].cards.count else { return }
            switch d.messages[m].cards[index] {
            case let .swap(id, w, day, slot, note, _): d.messages[m].cards[index] = .swap(recipeId: id, week: w, day: day, slot: slot, note: note, done: true)
            case .approveWeek: d.messages[m].cards[index] = .approveWeek(done: true)
            case let .listAdd(items, _): d.messages[m].cards[index] = .listAdd(items: items, done: true)
            default: break
            }
        }
    }

    func reset() {
        for file in data.photos.values { try? FileManager.default.removeItem(at: Self.dir.appending(path: file)) }
        mutate { $0 = Data() }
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
            d.weeks[.next] = []
            d.weekStart = now
            d.nextApproved = false
            d.dismissed = []
            if let p = d.profile {
                let planner = Planner(household: Household(profile: p), pantry: pantry)
                if (d.weeks[.this] ?? []).isEmpty { d.weeks[.this] = planner.draftWeek(.this) }
                d.weeks[.next] = planner.draftWeek(.next)
            }
        }
    }

    // MARK: Saving

    private func mutate(_ change: (inout Data) -> Void) {
        change(&data)
        save()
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
