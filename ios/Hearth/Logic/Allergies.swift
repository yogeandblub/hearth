import Foundation

/**
 * Allergies are stricter than dislikes: each one covers a whole family of ingredients, and the planner
 * never drafts a recipe containing any of them. `Profile.allergies` holds group ids ("dairy") or, for
 * things outside the groups, an ingredient key or the words the household typed ("kiwi").
 */
enum Allergies {
    struct Group: Hashable {
        let id: String
        let name: String
        let keys: [String] // ingredient keys and recipe tags this allergy rules out
        let words: [String] // what people type for it, matched at the start of a word (so "nuts" finds "nut")
    }

    /// Ordered for matching: peanuts before tree nuts, so "peanut" isn't read as "nut"
    static let groups: [Group] = [
        Group(id: "peanuts", name: "Peanuts", keys: ["peanuts", "peanut-butter"], words: ["peanut", "groundnut"]),
        Group(id: "tree-nuts", name: "Tree nuts", keys: ["walnuts", "almonds", "cashews", "pecans", "pine-nuts", "pistachios", "hazelnuts"],
              words: ["tree nut", "nut", "walnut", "almond", "cashew", "pecan", "pine nut", "pistachio", "hazelnut"]),
        Group(id: "dairy", name: "Dairy", keys: ["milk", "yogurt", "feta", "cheddar", "parmesan", "butter", "cream"],
              words: ["dairy", "milk", "lactose", "cheese", "yogurt", "yoghurt", "butter", "cream", "feta", "cheddar", "parmesan"]),
        Group(id: "eggs", name: "Eggs", keys: ["eggs"], words: ["egg"]),
        Group(id: "shellfish", name: "Shellfish", keys: ["shrimp", "prawns", "crab", "lobster", "mussels", "clams", "scallops"],
              words: ["shellfish", "shrimp", "prawn", "crab", "lobster", "mussel", "clam", "oyster", "scallop", "crustacean"]),
        // Not offered as buttons, but recognised when typed
        Group(id: "fish", name: "Fish", keys: ["salmon", "tuna", "cod", "fish-sauce"], words: ["fish", "salmon", "tuna", "cod"]),
        Group(id: "gluten", name: "Gluten", keys: ["pasta", "bread", "tortillas", "flour", "soy-sauce", "oats"],
              words: ["gluten", "wheat", "celiac", "coeliac", "bread", "pasta"]),
        Group(id: "soy", name: "Soy", keys: ["soy-sauce", "miso", "tofu"], words: ["soy", "soya", "tofu", "miso"]),
        Group(id: "sesame", name: "Sesame", keys: ["sesame", "hummus", "tahini"], words: ["sesame", "tahini"]),
    ]

    /// The five shown as buttons in onboarding
    static let common = Array(groups.prefix(5))

    static func group(_ id: String) -> Group? { groups.first { $0.id == id } }

    static func name(_ id: String) -> String {
        group(id)?.name ?? (Catalog.ingredientName(id) ?? id.replacingOccurrences(of: "-", with: " ")).capitalizedFirst
    }

    /// Every ingredient key and tag the household's allergies rule out
    static func blocked(_ ids: [String]) -> Set<String> {
        // Typed words cover both forms, so "mushroom" also rules out the "mushrooms" key or tag
        Set(ids.flatMap { group($0)?.keys ?? [$0, $0.hasSuffix("s") ? String($0.dropLast()) : $0 + "s"] })
    }

    /**
     * Reads what someone typed ("shrimp, kiwi and milk", "allergic to tree nuts") into allergy ids.
     * Each piece becomes a known group when it mentions one, else a known ingredient, else is kept as typed
     * so Grandma still sees it.
     */
    static func parse(_ text: String) -> [String] {
        let filler = #"\b(allergic|allergy|allergies|intolerant|intolerance|to|of|no|free|and|a|an|the|my|kid|kids|is|are|has|have)\b"#
        let pieces = text.lowercased()
            .components(separatedBy: CharacterSet(charactersIn: ",;/&\n+"))
            .flatMap { $0.components(separatedBy: " and ") }
            .map { $0.replacingOccurrences(of: filler, with: " ", options: .regularExpression)
                     .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) }
            .map { $0.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression) }
            .filter { !$0.isEmpty }

        var found: [String] = []
        for piece in pieces {
            let id = groups.first { g in g.words.contains { piece.range(of: "\\b\($0)", options: .regularExpression) != nil } }?.id
                ?? Catalog.ingredientKey(matching: piece)
                ?? piece.replacingOccurrences(of: " ", with: "-")
            if !found.contains(id) { found.append(id) }
        }
        return found
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/**
 * Diets the household keeps. Strict like allergies: `Planner.avoided` never drafts a dish with a ruled-out
 * ingredient. Vegan rules out every animal product, honey included.
 */
enum Diets {
    static let all: [(id: String, name: String, symbol: String)] = [
        ("vegetarian", "Vegetarian", "leaf.fill"), ("pescatarian", "Pescatarian", "fish.fill"), ("vegan", "Vegan", "carrot.fill"),
        ("other", "Other", "ellipsis.circle.fill"), // Grandma asks what it is after the tour
    ]
    /// The "no diet" answer, with its own icon
    static let noneSymbol = "fork.knife"
    static let meat = ["chicken", "beef", "pork", "bacon", "turkey", "lamb", "sausage", "ham"]
    static let seafood = ["salmon", "tuna", "cod", "fish-sauce", "shrimp", "prawns", "crab", "lobster", "mussels", "clams", "scallops"]
    static let animal = ["milk", "yogurt", "feta", "cheddar", "parmesan", "butter", "cream", "eggs", "honey"]

    static func name(_ id: String?) -> String? { all.first { $0.id == id }?.name }

    /// Ingredient keys (and recipe tags) a diet rules out
    static func blocked(_ id: String?) -> Set<String> {
        switch id {
        case "vegetarian": Set(meat + seafood)
        case "pescatarian": Set(meat)
        case "vegan": Set(meat + seafood + animal)
        default: []
        }
    }
}
