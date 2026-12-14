import SwiftUI

/// A recipe: your photo, why Grandma picked it, what's at home and what's missing, and the steps
struct RecipeScreen: View {
    @Environment(AppStore.self) private var store
    let route: RecipeRoute

    var body: some View {
        if let r = Catalog.recipe(route.recipeId), let planner = store.planner {
            ScrollView { content(r, planner).padding(.bottom, 120) }
                .background(Color.hearthBackground)
                .navigationBarTitleDisplayMode(.inline)
        } else {
            Text("Recipe not found").font(.hearthTitle).foregroundStyle(Color.hearthInk)
        }
    }

    private func content(_ r: Recipe, _ planner: Planner) -> some View {
        let cov = planner.coverage(r)
        let reasons = planner.whyPicked(r, route.week, route.day)
        let onList = Set(store.groceries?.all.map(\.name) ?? [])
        let allAdded = cov.missing.allSatisfy { onList.contains($0.ingredient.name) }
        let photo = Binding(get: { store.photo(for: r.id) }, set: { store.setPhoto($0, for: r.id) })

        return VStack(alignment: .leading, spacing: 20) {
            RecipePhoto(source: photo.wrappedValue, placeholder: r.placeholder)
                .frame(height: 280)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
                .overlay(alignment: .bottomTrailing) { AddPhotoButton(source: photo).padding(12) }

            VStack(alignment: .leading, spacing: 12) {
                Text(r.name).font(.hearthHero).foregroundStyle(Color.hearthInk).fixedSize(horizontal: false, vertical: true)
                ChipRow(chips: (route.slot.map { [Chip(text: "\(Days.label(route.week, route.day)) \($0.rawValue.lowercased())", kind: .neutral, symbol: $0.symbol)] } ?? [])
                    + [Chip(text: "\(r.minutes) min", kind: .time), Chip(text: "Serves \(r.servings)", kind: .neutral, symbol: "person.2.fill"), coverageChip(cov)])
            }

            if !reasons.isEmpty {
                CardSurface(fill: .blush) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 10) {
                            GrandmaView(isIdle: false).frame(width: 32)
                            Text("Why I picked this").font(.hearthHeadline)
                        }
                        ForEach(reasons, id: \.self) { reason in
                            Label(reason.text, systemImage: reason.kind.symbol).font(.hearthBody)
                        }
                    }
                    .foregroundStyle(Color.hearthInk)
                }
            }

            SectionTitle(text: "Ingredients")
            CardSurface {
                VStack(alignment: .leading, spacing: 12) {
                    if !cov.missing.isEmpty {
                        Text("MISSING (\(cov.missing.count))").font(.hearthData)
                        ForEach(cov.missing, id: \.self) { m in
                            HStack {
                                Image(systemName: "cart").frame(width: 22)
                                Text(m.ingredient.name).font(.hearthBody.weight(.semibold))
                                Spacer()
                                if let d = m.deal { Chip(text: "\(d.save) at \(d.store)", kind: .deal) }
                                Text(m.ingredient.qty).font(.hearthData)
                            }
                        }
                        Button(allAdded ? "On your list" : "Add missing to list") {
                            store.addToList(cov.missing.map(\.ingredient.name))
                        }
                        .buttonStyle(HearthButtonStyle(kind: allAdded ? .secondary : .primary, fullWidth: true))
                        .disabled(allAdded)
                        .sensoryFeedback(.success, trigger: allAdded)
                        Divider().overlay(Color.hearthLine).padding(.vertical, 4)
                    }
                    Text("AT HOME (\(cov.have.count))").font(.hearthData)
                    ForEach(cov.have, id: \.self) { i in
                        HStack {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.mint).frame(width: 22)
                            Text(i.name).font(.hearthBody)
                            Spacer()
                            if let d = store.pantryByKey[i.key]?.daysLeft, d <= 3 { Chip(text: expiryText(d), kind: .useSoon) }
                            Text(i.qty).font(.hearthData)
                        }
                    }
                }
                .foregroundStyle(Color.hearthInk)
            }

            SectionTitle(text: "Steps")
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(r.steps.enumerated()), id: \.offset) { n, step in
                    HStack(alignment: .top, spacing: 14) {
                        Text("\(n + 1)").font(.hearthData.weight(.bold))
                            .frame(width: 30, height: 30).background(Circle().fill(Color.lilac))
                        Text(step).font(.hearthBody).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .foregroundStyle(Color.hearthInk)
        }
        .padding(.horizontal, Metrics.gutter)
    }
}
