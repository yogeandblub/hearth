import SwiftUI

extension BusyBlock: Identifiable {
    var id: String { "\(start.timeIntervalSince1970)-\(end.timeIntervalSince1970)-\(title ?? "")" }
}

/**
 * One calendar event: what it is, when and where, its description, and what Grandma did about it (left a
 * meal off for eating out, kept the day quick, or for a potluck, a dish to bring with Add to list). Opened
 * from Plan's day cards and the calendar sheet.
 */
struct EventSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let event: BusyBlock
    @State private var added = false

    var body: some View {
        let reading = EventRead.read(event)
        let at = EventRead.place(event.start)
        let busy = event.takesTime && at.map { store.household?.busy[$0.week]?.contains($0.day) ?? false } == true
        NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(event.title ?? "Busy").font(.hearthTitle).fixedSize(horizontal: false, vertical: true)
                    Label(when, systemImage: "clock.fill").font(.hearthBody)
                    if let place = event.location, !place.isEmpty {
                        Label(place, systemImage: "mappin.and.ellipse").font(.hearthBody)
                    }
                    if event.free == true { Label("Marked free on your calendar", systemImage: "circle.dashed").font(.hearthBody) }
                }
                if let notes = event.notes, !notes.isEmpty {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text("DESCRIPTION").font(.hearthData)
                        Text(notes).font(.hearthBody).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    }
                }
                if let why = EventRead.explain(event, busy: busy) {
                    Divider().overlay(Color.hearthLine)
                    HStack(alignment: .top, spacing: Space.m) {
                        GrandmaView().frame(width: 36)
                        Text(why).font(.hearthBody).fixedSize(horizontal: false, vertical: true)
                    }
                }
                if reading.potluck, let dish = potluckDish { potluck(dish) }
                Button {
                    let day = event.start.formatted(.dateTime.weekday(.wide))
                    dismiss()
                    Task {
                        try? await Task.sleep(for: .milliseconds(450)) // the sheet closes before chat opens
                        store.openChat("About \(event.title ?? "my event") on \(day): ", from: "calendar:\(event.id)")
                    }
                } label: { Label("Ask Grandma about this", systemImage: "bubble.left.fill") }
                .buttonStyle(.hearth(.secondary, fullWidth: true))
            }
            .foregroundStyle(Color.hearthInk)
            .padding(Metrics.gutter)
        }
        .background(Color.hearthBackground)
        .recipeDestinations()
        }
    }

    /// "Thursday, December 17 · 7 PM – 9 PM", or "All day"
    private var when: String {
        let day = event.start.formatted(.dateTime.weekday(.wide).month(.wide).day())
        if event.allDay == true { return "\(day) · All day" }
        let t = { (d: Date) in d.formatted(.dateTime.hour().minute()).replacingOccurrences(of: ":00", with: "") }
        return "\(day) · \(t(event.start)) – \(t(event.end))"
    }

    /// Something to bring: a snack or shareable dish the household can eat, needing the fewest new groceries
    private var potluckDish: Recipe? {
        guard let planner = store.planner else { return nil }
        return Catalog.recipes.map(Catalog.adapted)
            .filter { !planner.avoided($0) && ($0.tags.contains("snack") || $0.servings >= 3) }
            .min { planner.coverage($0).missing.count < planner.coverage($1).missing.count }
    }

    private func potluck(_ r: Recipe) -> some View {
        let missing = store.planner?.coverage(r).missing.map(\.ingredient.name) ?? []
        return CardSurface {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("TO BRING").font(.hearthData)
                NavigationLink(value: RecipeRoute(recipeId: r.id, week: .this, day: Days.today, slot: nil)) {
                    MealRow(recipe: r, photo: store.photo(for: r.id))
                }
                .buttonStyle(.plain)
                Text(missing.isEmpty ? "You have everything for it." : "You'd need \(andList(missing.map { $0.lowercased() })).")
                    .font(.hearthBody)
                if !missing.isEmpty {
                    Button(added ? "On your list" : "Add to list") {
                        withAnimation(.snappy) { store.addToList(missing); added = true }
                    }
                    .buttonStyle(.hearth(.primary, fullWidth: true))
                    .disabled(added)
                    .sensoryFeedback(.success, trigger: added)
                }
            }
        }
    }
}
