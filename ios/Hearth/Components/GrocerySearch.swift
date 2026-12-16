import SwiftUI

/**
 * A search field that suggests groceries as you type, forgiving typos ("bannana" finds Bananas,
 * "yougurt" finds Yogurt). Used by the List's add field and onboarding's cupboard page.
 *
 * Return picks the best suggestion, or what was typed when nothing matches; the last row always offers
 * to add exactly what was typed, so an unusual item is never forced into a suggestion.
 */
struct GrocerySearchField: View {
    @Binding var text: String
    var placeholder = "Search groceries"
    /// Names not to suggest (already on the list, already ticked)
    var exclude: Set<String> = []
    var onPick: (String) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        let field = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let typed = text.trimmingCharacters(in: .whitespaces)
        let matches = GroceryWords.suggestions(for: typed, excluding: exclude)
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold))
                TextField(placeholder, text: $text)
                    .focused($focused)
                    .submitLabel(.done)
                    .autocorrectionDisabled() // our own suggestions do the correcting
                    .onSubmit { pick(matches.first ?? typed) }
                if !text.isEmpty {
                    Button { text = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 18)) }
                        .accessibilityLabel("Clear")
                }
            }
            .padding(.horizontal, Space.l).frame(minHeight: 44)
            .background(field.fill(Color.hearthCard).overlay(field.strokeBorder(Color.hearthLine)))

            if !typed.isEmpty {
                CardSurface {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(matches, id: \.self) { name in
                            row(name, symbol: "plus.circle.fill")
                            Divider().overlay(Color.hearthLine)
                        }
                        // Exactly what was typed, unless a suggestion already is that
                        if !matches.contains(where: { $0.caseInsensitiveCompare(typed) == .orderedSame }) {
                            row(typed.capitalizedFirst, symbol: "text.cursor", label: "Add “\(typed)”")
                        }
                    }
                }
                .transition(.opacity)
            }
        }
        .foregroundStyle(Color.hearthInk)
        .animation(.snappy, value: typed.isEmpty)
    }

    private func row(_ name: String, symbol: String, label: String? = nil) -> some View {
        Button { pick(name) } label: {
            HStack(spacing: Space.m) {
                Image(systemName: symbol).font(.system(size: 18, weight: .semibold))
                Text(label ?? name).font(.hearthBody)
                Spacer(minLength: 0)
            }
            .padding(.vertical, Space.s)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func pick(_ name: String) {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        onPick(n.capitalizedFirst)
        text = ""
    }
}

/// What people buy, for suggestions: everyday groceries plus every ingredient in the recipe book
enum GroceryWords {
    static let common = [
        "Apples", "Avocados", "Bacon", "Bagels", "Baking soda", "Bananas", "Basil", "Bell peppers", "Black beans",
        "Blueberries", "Bread", "Broccoli", "Brown sugar", "Butter", "Carrots", "Cauliflower", "Celery", "Cereal",
        "Cheddar", "Chicken breasts", "Chicken thighs", "Chickpeas", "Chili powder", "Chips", "Chocolate", "Cilantro",
        "Cinnamon", "Coconut milk", "Coffee", "Cookies", "Corn", "Crackers", "Cream cheese", "Cucumber", "Cumin",
        "Dish soap", "Eggs", "Feta", "Flour", "Garlic", "Ginger", "Granola", "Grapes", "Greek yogurt", "Green beans",
        "Ground beef", "Ground turkey", "Ham", "Heavy cream", "Honey", "Hot sauce", "Hummus", "Ice cream", "Jam",
        "Juice", "Kale", "Ketchup", "Lemons", "Lentils", "Lettuce", "Limes", "Maple syrup", "Mayonnaise", "Milk",
        "Miso", "Mushrooms", "Mustard", "Oat milk", "Oats", "Olive oil", "Onions", "Orange juice", "Oranges",
        "Oregano", "Paper towels", "Parmesan", "Pasta", "Peanut butter", "Pears", "Peas", "Pepper", "Pork chops",
        "Potatoes", "Rice", "Salmon", "Salsa", "Salt", "Sausage", "Scallions", "Sesame seeds", "Shrimp", "Soy sauce",
        "Spinach", "Strawberries", "Sugar", "Sweet potatoes", "Tea", "Toilet paper", "Tofu", "Tomatoes", "Tortillas",
        "Tuna", "Vanilla", "Vegetable oil", "Vinegar", "Water", "Watermelon", "Yogurt", "Zucchini",
    ]

    static let all: [String] = {
        var seen = Set<String>(), out: [String] = []
        for n in common + Catalog.recipes.flatMap(\.ingredients).map(\.name) where seen.insert(n.lowercased()).inserted {
            out.append(n)
        }
        return out
    }()

    /// The best five matches, best first: starts with what was typed, then a word that does, then contains
    /// it, then close spellings (one slip for short words, two for longer ones)
    static func suggestions(for typed: String, excluding: Set<String> = [], limit: Int = 5) -> [String] {
        let q = typed.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        let skip = Set(excluding.map { $0.lowercased() })
        return all.compactMap { name -> (String, Int)? in
            let n = name.lowercased()
            guard !skip.contains(n), let s = score(q, n) else { return nil }
            return (name, s)
        }
        .sorted { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0.count < $1.0.count }
        .prefix(limit).map(\.0)
    }

    private static func score(_ q: String, _ n: String) -> Int? {
        if n == q { return 0 }
        if n.hasPrefix(q) { return 1 }
        let words = n.split(separator: " ").map(String.init)
        if words.contains(where: { $0.hasPrefix(q) }) { return 2 }
        if q.count >= 3, n.contains(q) { return 3 }
        // Typos: compare with the whole name, each word, and the same-length start of each
        let allowed = q.count <= 3 ? 0 : q.count <= 5 ? 1 : 2
        guard allowed > 0 else { return nil }
        let targets = [n] + words + ([n] + words).map { String($0.prefix(q.count)) }
        let best = targets.map { distance(q, $0) }.min() ?? .max
        return best <= allowed ? 4 + best : nil
    }

    /// Edits needed to turn one word into the other (insert, delete, change, or swap two neighbours)
    static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var d = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in 0...a.count { d[i][0] = i }
        for j in 0...b.count { d[0][j] = j }
        for i in 1...a.count {
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1) }
            }
        }
        return d[a.count][b.count]
    }
}
