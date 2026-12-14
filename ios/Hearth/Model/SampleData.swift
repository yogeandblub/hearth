import Foundation

// Sample data shaped like what Grandma will produce, ported from the web version (src/data/mock.ts).
// Recipes were generated from that file, so both apps describe the same dishes.

enum Catalog {
    // Choices Grandma can learn about. Keys match recipe tags or ingredient keys.
    static let tasteOptions = ["lemon", "mediterranean", "vegetarian", "quick", "mexican", "japanese", "indian", "pasta", "soup", "eggs", "chicken", "salmon", "rice", "comfort", "one-pot", "sheet-pan"]
    static let avoidOptions = ["mushrooms", "chicken", "salmon", "eggs", "feta", "cheddar", "parmesan", "chickpeas", "black-beans", "spinach", "pasta", "rice"]

    static let deals: [Deal] = [
        Deal(key: "salmon", store: "Market Basket", save: "$4.00 off", amount: 4),
        Deal(key: "coconut-milk", store: "Stop & Shop", save: "$0.75 off", amount: 0.75),
        Deal(key: "berries", store: "Market Basket", save: "2 for $6", amount: 2),
        Deal(key: "limes", store: "Stop & Shop", save: "5 for $2", amount: 1),
    ]

    /// Typical shelf prices for things the household usually buys
    static let prices: [String: Double] = [
        "salmon": 12, "green-beans": 2.5, "scallions": 1.2, "coconut-milk": 2.25, "berries": 5,
        "cucumber": 1, "cabbage": 2, "limes": 2.5, "mushrooms": 3,
    ]

    private static func i(_ key: String, _ name: String, _ qty: String) -> RecipeIngredient { RecipeIngredient(key: key, name: name, qty: qty) }

    static let recipes: [Recipe] = [
        Recipe(id: "lemon-chicken", name: "Sheet-pan lemon chicken", minutes: 25, servings: 2,
               tags: ["lemon", "chicken", "mediterranean", "sheet-pan", "quick"], tint: 0xF3E3B5,
               ingredients: [i("chicken", "Chicken thighs", "4"), i("lemon", "Lemon", "1"), i("garlic", "Garlic", "3 cloves"), i("potatoes", "Potatoes", "400 g"), i("green-beans", "Green beans", "200 g"), i("olive-oil", "Olive oil", "2 tbsp"), i("oregano", "Dried oregano", "1 tsp")],
               steps: ["Heat the oven to 220°C.", "Toss halved potatoes with oil, salt and oregano; roast 10 minutes.", "Add chicken, lemon slices, garlic and green beans to the tray.", "Roast 15 minutes until the chicken is cooked through. Squeeze the roasted lemon over everything."]),
        Recipe(id: "spinach-frittata", name: "Spinach and feta frittata", minutes: 20, servings: 2,
               tags: ["eggs", "spinach", "vegetarian", "mediterranean", "quick"], tint: 0xDCEBCF,
               ingredients: [i("eggs", "Eggs", "6"), i("spinach", "Spinach", "150 g"), i("feta", "Feta", "80 g"), i("onion", "Onion", "1"), i("milk", "Milk", "3 tbsp")],
               steps: ["Soften sliced onion in an oven-safe pan.", "Wilt the spinach in the pan.", "Whisk eggs with milk, pour over, crumble in feta.", "Cook 5 minutes, then finish under the grill until set."]),
        Recipe(id: "miso-salmon", name: "Miso-glazed salmon and rice", minutes: 30, servings: 2,
               tags: ["salmon", "japanese", "rice", "quick"], tint: 0xF5D6C6,
               ingredients: [i("salmon", "Salmon fillets", "2"), i("miso", "White miso", "2 tbsp"), i("honey", "Honey", "1 tbsp"), i("rice", "Rice", "150 g"), i("scallions", "Scallions", "3"), i("sesame", "Sesame seeds", "1 tsp")],
               steps: ["Start the rice.", "Mix miso and honey; brush over the salmon.", "Roast at 200°C for 12 minutes.", "Serve over rice with scallions and sesame."]),
        Recipe(id: "chickpea-curry", name: "Chickpea and spinach curry", minutes: 35, servings: 3,
               tags: ["vegetarian", "curry", "indian", "one-pot", "spinach"], tint: 0xF2D59B,
               ingredients: [i("chickpeas", "Chickpeas", "2 cans"), i("coconut-milk", "Coconut milk", "1 can"), i("spinach", "Spinach", "100 g"), i("onion", "Onion", "1"), i("garlic", "Garlic", "2 cloves"), i("curry-paste", "Curry paste", "2 tbsp"), i("rice", "Rice", "150 g")],
               steps: ["Fry onion and garlic until soft.", "Stir in curry paste for a minute.", "Add chickpeas and coconut milk; simmer 15 minutes.", "Stir in spinach and serve with rice."]),
        Recipe(id: "overnight-oats", name: "Overnight oats with berries", minutes: 5, servings: 2,
               tags: ["breakfast", "oats", "quick", "vegetarian"], tint: 0xE7DDF0,
               ingredients: [i("oats", "Rolled oats", "100 g"), i("milk", "Milk", "250 ml"), i("berries", "Mixed berries", "150 g"), i("honey", "Honey", "1 tbsp")],
               steps: ["Mix oats and milk in two jars.", "Refrigerate overnight.", "Top with berries and honey."]),
        Recipe(id: "yogurt-bowl", name: "Yogurt, honey and walnut bowl", minutes: 5, servings: 2,
               tags: ["breakfast", "yogurt", "quick", "vegetarian", "mediterranean"], tint: 0xF4EBDD,
               ingredients: [i("yogurt", "Greek yogurt", "300 g"), i("honey", "Honey", "2 tbsp"), i("walnuts", "Walnuts", "40 g")],
               steps: ["Spoon yogurt into bowls.", "Top with walnuts and honey."]),
        Recipe(id: "hummus-wraps", name: "Hummus and veggie wraps", minutes: 10, servings: 2,
               tags: ["lunch", "vegetarian", "quick", "mediterranean"], tint: 0xE3E8CF,
               ingredients: [i("tortillas", "Tortillas", "2"), i("hummus", "Hummus", "4 tbsp"), i("spinach", "Spinach", "1 handful"), i("feta", "Feta", "40 g"), i("cucumber", "Cucumber", "1")],
               steps: ["Spread hummus over the tortillas.", "Layer spinach, sliced cucumber and feta.", "Roll tightly and halve."]),
        Recipe(id: "lemony-pasta", name: "Lemony garlic pasta", minutes: 20, servings: 2,
               tags: ["lemon", "pasta", "garlic", "vegetarian", "quick", "mediterranean"], tint: 0xF6EBB4,
               ingredients: [i("pasta", "Spaghetti", "200 g"), i("lemon", "Lemon", "1"), i("garlic", "Garlic", "3 cloves"), i("parmesan", "Parmesan", "40 g"), i("olive-oil", "Olive oil", "3 tbsp")],
               steps: ["Cook the pasta.", "Gently fry garlic in oil.", "Toss pasta with garlic oil, lemon zest and juice, parmesan and pasta water."]),
        Recipe(id: "black-bean-tacos", name: "Black bean tacos with lime slaw", minutes: 25, servings: 2,
               tags: ["mexican", "vegetarian", "beans", "lime", "quick"], tint: 0xD9E6D2,
               ingredients: [i("black-beans", "Black beans", "1 can"), i("tortillas", "Tortillas", "6"), i("cabbage", "Red cabbage", "1/4"), i("limes", "Limes", "2"), i("feta", "Feta", "40 g")],
               steps: ["Warm and season the beans.", "Shred cabbage and toss with lime juice and salt.", "Fill warm tortillas with beans, slaw and crumbled feta."]),
        Recipe(id: "tomato-soup", name: "Roasted tomato soup and grilled cheese", minutes: 40, servings: 2,
               tags: ["soup", "comfort", "vegetarian"], tint: 0xF3C9B8,
               ingredients: [i("tomatoes", "Canned tomatoes", "2 cans"), i("onion", "Onion", "1"), i("garlic", "Garlic", "2 cloves"), i("bread", "Sourdough", "4 slices"), i("cheddar", "Cheddar", "80 g")],
               steps: ["Roast onion and garlic.", "Simmer with tomatoes for 15 minutes, then blend.", "Toast sourdough with cheddar in a pan."]),
        Recipe(id: "fried-rice", name: "Egg fried rice with peas", minutes: 15, servings: 2,
               tags: ["lunch", "rice", "eggs", "quick"], tint: 0xF1E2B8,
               ingredients: [i("rice", "Cooked rice", "2 cups"), i("eggs", "Eggs", "2"), i("peas", "Frozen peas", "1 cup"), i("soy-sauce", "Soy sauce", "2 tbsp"), i("scallions", "Scallions", "2")],
               steps: ["Scramble the eggs and set aside.", "Fry rice and peas over high heat.", "Add soy sauce and eggs; finish with scallions."]),
        Recipe(id: "lemon-shakshuka", name: "Lemony greens shakshuka", minutes: 30, servings: 2,
               tags: ["eggs", "spinach", "lemon", "vegetarian", "mediterranean"], tint: 0xD6E7C4,
               ingredients: [i("eggs", "Eggs", "4"), i("spinach", "Spinach", "150 g"), i("lemon", "Lemon", "1"), i("onion", "Onion", "1"), i("feta", "Feta", "60 g"), i("garlic", "Garlic", "2 cloves")],
               steps: ["Soften onion and garlic.", "Wilt spinach with lemon zest.", "Make wells and crack in the eggs; cover until set.", "Finish with feta and lemon juice."]),
    ]

    static func recipe(_ id: String) -> Recipe? { recipes.first { $0.id == id } }
    static func deal(_ key: String) -> Deal? { deals.first { $0.key == key } }

    /// A first pantry. Days are counted from today, so spoilage looks right on any day the app is opened.
    static func samplePantry() -> [PantryItem] {
        func item(_ key: String, _ name: String, _ days: Int? = nil) -> PantryItem {
            PantryItem(key: key, name: name, expires: days.map { Calendar.current.date(byAdding: .day, value: $0, to: .now)! })
        }
        return [
            item("chicken", "Chicken thighs", 2), item("spinach", "Spinach", 1), item("feta", "Feta", 6),
            item("eggs", "Eggs", 12), item("lemon", "Lemons"), item("garlic", "Garlic"), item("potatoes", "Potatoes"),
            item("olive-oil", "Olive oil"), item("oregano", "Dried oregano"), item("onion", "Onions"),
            item("milk", "Milk", 4), item("rice", "Rice"), item("miso", "White miso"), item("sesame", "Sesame seeds"),
            item("chickpeas", "Chickpeas"), item("curry-paste", "Curry paste"), item("oats", "Rolled oats"),
            item("honey", "Honey"), item("yogurt", "Greek yogurt", 3), item("walnuts", "Walnuts"),
            item("tortillas", "Tortillas"), item("hummus", "Hummus", 5), item("pasta", "Spaghetti"),
            item("parmesan", "Parmesan"), item("black-beans", "Black beans"), item("tomatoes", "Canned tomatoes"),
            item("bread", "Sourdough", 2), item("cheddar", "Cheddar"), item("soy-sauce", "Soy sauce"), item("peas", "Frozen peas"),
        ]
    }

    /// Used by "Use a sample household" during onboarding
    static let sampleProfile = Profile(
        people: 2, meals: [.breakfast, .lunch, .dinner], likes: ["lemon", "mediterranean", "quick", "vegetarian"],
        avoid: ["mushrooms"], busyDays: [1, 3], busyMinutes: 30,
        ratings: ["lemony-pasta": 5, "black-bean-tacos": 4, "tomato-soup": 3], budget: 90,
        notes: ["Weeknights are rushed; weekends have time to cook"])

    /// Spent so far this week (stands in for real receipts)
    static let weekSpent: Double = 64
}
