import Foundation

// Sample data shaped like what Grandma will produce, ported from the web version (src/data/mock.ts).
// Recipes were generated from that file, so both apps describe the same dishes.

enum Catalog {
    // Choices Grandma can learn about. Keys match recipe tags or ingredient keys.
    static let tasteOptions = ["lemon", "mediterranean", "vegetarian", "quick", "mexican", "japanese", "indian", "pasta", "soup", "eggs", "chicken", "salmon", "rice", "comfort", "one-pot", "sheet-pan"]
    static let avoidOptions = ["mushrooms", "chicken", "salmon", "eggs", "feta", "cheddar", "parmesan", "chickpeas", "black-beans", "spinach", "pasta", "rice"]

    /// Where the household shops (`AppStore` keeps it in step with `Data.stores`), home store first
    static var shopStores: [String] = []

    /**
     * This week's deals at the household's stores. The sample deals are written for two chains; once the
     * household picks its stores they're placed there: at a store whose name matches the chain, else spread
     * over the stores they picked (all at the one store when they shop at one).
     */
    /// Coupons come from the household's stores, so until they pick one there are none. Stores that skip
    /// coupons entirely are left out: with only those, there are no deals to clip either.
    static var deals: [Deal] {
        guard !shopStores.isEmpty else { return [] }
        let couponStores = shopStores.filter(runsCoupons)
        guard !couponStores.isEmpty else { return [] }
        let chains = Array(Set(sampleDeals.map(\.store))).sorted()
        return sampleDeals.map { d in
            let store = couponStores.first { $0.localizedCaseInsensitiveContains(d.store) }
                ?? couponStores[(chains.firstIndex(of: d.store) ?? 0) % couponStores.count]
            return Deal(key: d.key, store: store, save: d.save, amount: d.amount)
        }
    }

    /// Food that's made ahead, and when: the night before (overnight oats need 6 hours in the fridge) or on
    /// the weekend before the week (snacks that keep, and pots that reheat in minutes on a busy evening).
    struct Prep {
        enum When { case nightBefore, weekend }
        let when: When
        let task: String // what to do, in Grandma's words
        let minutes: Int
        let reheat: Int? // a batch dish: minutes to warm it on the day
    }
    static let prep: [String: Prep] = [
        "overnight-oats": Prep(when: .nightBefore, task: "Stir the oats into the milk with the honey, cover and chill. They need 6 hours.", minutes: 5, reheat: nil),
        "apple-baked-oats": Prep(when: .nightBefore, task: "Bake it tonight; it reheats in a minute in the morning.", minutes: 40, reheat: 2),
        "honey-oat-bites": Prep(when: .weekend, task: "Roll the honey oat bites. They keep all week in a tin.", minutes: 15, reheat: nil),
        "roasted-chickpeas": Prep(when: .weekend, task: "Roast the chickpeas. They stay crisp for 4 days in a jar.", minutes: 25, reheat: nil),
        "lentil-soup": Prep(when: .weekend, task: "Cook a pot of the lentil soup. It keeps 4 days in the fridge and reheats in 10 minutes.", minutes: 30, reheat: 10),
        "bean-chili": Prep(when: .weekend, task: "Cook the chili. It's better the next day and reheats in 10 minutes.", minutes: 30, reheat: 10),
        "chickpea-curry": Prep(when: .weekend, task: "Cook the curry and rice. They keep 3 days and reheat in 10 minutes.", minutes: 35, reheat: 10),
    ]

    /// Chains known for everyday low prices and no coupons or digital deals
    static let noCouponChains = ["trader joe", "aldi", "lidl", "costco", "grocery outlet", "winco"]
    static func runsCoupons(_ store: String) -> Bool {
        !noCouponChains.contains { store.lowercased().replacingOccurrences(of: "’", with: "'").contains($0) }
    }

    static let sampleDeals: [Deal] = [
        Deal(key: "salmon", store: "Market Basket", save: "$4.00 off", amount: 4),
        Deal(key: "coconut-milk", store: "Stop & Shop", save: "$0.75 off", amount: 0.75),
        Deal(key: "berries", store: "Market Basket", save: "2 for $6", amount: 2),
        Deal(key: "limes", store: "Stop & Shop", save: "5 for $2", amount: 1),
        Deal(key: "tomatoes", store: "Stop & Shop", save: "$1.00 off 2", amount: 1),
        Deal(key: "chickpeas", store: "Market Basket", save: "Buy one get one", amount: 1.1),
        Deal(key: "yogurt", store: "Market Basket", save: "$0.80 off", amount: 0.8),
        Deal(key: "honey", store: "Stop & Shop", save: "$1.50 off", amount: 1.5),
    ]

    /// Typical shelf prices for things the household usually buys
    static let prices: [String: Double] = [
        "salmon": 12, "green-beans": 2.5, "scallions": 1.2, "coconut-milk": 2.25, "berries": 5,
        "cucumber": 1, "cabbage": 2, "limes": 2.5, "mushrooms": 3, "apples": 3, "peanut-butter": 3.5, "carrots": 1.5, "tomatoes": 1.8, "chickpeas": 1.1, "yogurt": 4.5, "honey": 6, "tofu": 2.5, "broccoli": 2, "lentils": 2, "corn": 1.2, "basil": 2.5, "celery": 2, "flour": 2.5, "sugar": 2.5, "butter": 4.5,
    ]

    static func estimatedPrice(_ key: String?) -> Double {
        key.flatMap { prices[$0] } ?? 3
    }

    private static func i(_ key: String, _ name: String, _ qty: String) -> RecipeIngredient { RecipeIngredient(key: key, name: name, qty: qty) }

    /// The recipe book: the sample recipes plus any of Grandma's secret recipes the household unlocked
    static var recipes: [Recipe] { baseRecipes + secretRecipes.filter { unlockedSecrets.contains($0.id) } }
    /// Secret recipes bought with sticker points (`AppStore` keeps it in step with the saved progress)
    static var unlockedSecrets: Set<String> = []
    static func isSecret(_ id: String) -> Bool { secretRecipes.contains { $0.id == id } }

    static let baseRecipes: [Recipe] = [
        Recipe(id: "lemon-chicken", name: "Sheet-pan lemon chicken", minutes: 35, servings: 2,
               tags: ["lemon", "chicken", "mediterranean", "sheet-pan", "quick"], tint: 0xF3E3B5,
               ingredients: [i("chicken", "Boneless chicken thighs", "4"), i("lemon", "Lemon", "1"), i("garlic", "Garlic", "3 cloves"), i("potatoes", "Potatoes", "400 g"), i("green-beans", "Green beans", "200 g"), i("olive-oil", "Olive oil", "2 tbsp"), i("oregano", "Dried oregano", "1 tsp")],
               steps: ["Heat the oven to 220°C (425°F) with a large tray inside, so it's hot when the potatoes go on.",
                       "Cut the potatoes into 2 cm chunks. Toss with 1 tablespoon of the oil, the oregano, half a teaspoon of salt and some pepper.",
                       "Tip the potatoes onto the hot tray in one layer and roast for 15 minutes.",
                       "Meanwhile, pat the chicken thighs dry and rub them with the rest of the oil, salt and pepper. Slice the lemon into rounds and lightly crush the garlic cloves in their skins. Trim the green beans.",
                       "Turn the potatoes, push them to the edges, and lay the chicken in the middle with the lemon slices and garlic around it. Roast for 12 minutes.",
                       "Scatter the green beans over the tray and roast for 8 more minutes, until the chicken is golden and the juices run clear (75°C / 165°F inside).",
                       "Squeeze the soft roasted garlic out of its skins and the roasted lemon over everything. Spoon the tray juices over the chicken before serving."]),
        Recipe(id: "spinach-frittata", name: "Spinach and feta frittata", minutes: 20, servings: 2,
               tags: ["eggs", "spinach", "vegetarian", "mediterranean", "quick"], tint: 0xDCEBCF,
               ingredients: [i("eggs", "Eggs", "6"), i("spinach", "Spinach", "150 g"), i("feta", "Feta", "80 g"), i("onion", "Onion", "1"), i("milk", "Milk", "3 tbsp")],
               steps: ["Heat the grill (broiler) to high. Slice the onion thinly.",
                       "Warm a little oil in a 20–24 cm oven-safe frying pan over medium heat. Cook the onion with a pinch of salt for 5 minutes, stirring now and then, until soft and just golden.",
                       "Add the spinach a handful at a time and stir until it wilts, about 2 minutes. Spread it evenly over the pan.",
                       "Whisk the eggs with the milk, a pinch of salt and plenty of pepper until the yolks and whites are fully mixed.",
                       "Pour the eggs over the spinach and crumble the feta on top. Turn the heat to low and cook without stirring for 6–8 minutes, until the edges are set but the middle still wobbles.",
                       "Slide the pan under the grill for 2–3 minutes, until the top is puffed, set and lightly golden. Watch it closely; it colours fast.",
                       "Rest for 2 minutes, then loosen the edges with a spatula and cut into wedges."]),
        Recipe(id: "miso-salmon", name: "Miso-glazed salmon and rice", minutes: 30, servings: 2,
               tags: ["salmon", "japanese", "rice", "quick"], tint: 0xF5D6C6,
               ingredients: [i("salmon", "Salmon fillets", "2"), i("miso", "White miso", "2 tbsp"), i("honey", "Honey", "1 tbsp"), i("rice", "Rice", "150 g"), i("scallions", "Scallions", "3"), i("sesame", "Sesame seeds", "1 tsp")],
               steps: ["Rinse the rice until the water runs clear. Put it in a pan with 300 ml water and a pinch of salt, bring to the boil, then cover and cook on the lowest heat for 12 minutes. Turn off the heat and leave it covered.",
                       "Heat the oven to 200°C (400°F) and line a small tray with baking paper.",
                       "Stir the miso and honey together with 1 teaspoon of water until smooth.",
                       "Pat the salmon dry, put it skin-side down on the tray, and spread the miso glaze over the tops and sides.",
                       "Roast for 10–12 minutes, until the salmon flakes easily in the thickest part and the glaze is caramelised at the edges.",
                       "Meanwhile, slice the scallions thinly, keeping the green tops separate.",
                       "Fluff the rice with a fork and divide between bowls. Set the salmon on top and finish with the scallions and sesame seeds."]),
        Recipe(id: "chickpea-curry", name: "Chickpea and spinach curry", minutes: 35, servings: 3,
               tags: ["vegetarian", "curry", "indian", "one-pot", "spinach"], tint: 0xF2D59B,
               ingredients: [i("chickpeas", "Chickpeas", "2 cans"), i("coconut-milk", "Coconut milk", "1 can"), i("spinach", "Spinach", "100 g"), i("onion", "Onion", "1"), i("garlic", "Garlic", "2 cloves"), i("curry-paste", "Curry paste", "2 tbsp"), i("rice", "Rice", "150 g")],
               steps: ["Start the rice: rinse it, cover with 300 ml water and a pinch of salt, bring to the boil, then cover and cook on low for 12 minutes and leave to steam.",
                       "Finely chop the onion and garlic. Drain and rinse the chickpeas.",
                       "Warm a tablespoon of oil in a wide pan over medium heat. Cook the onion with a pinch of salt for 6–8 minutes until soft and golden, then add the garlic for 1 minute.",
                       "Stir in the curry paste and cook for 1–2 minutes, stirring, until it smells fragrant and darkens slightly.",
                       "Add the chickpeas and coconut milk, plus half a can of water. Bring to a gentle simmer and cook for 15 minutes, stirring now and then, until slightly thickened.",
                       "Stir in the spinach until it wilts, about 1 minute. Taste and add salt if needed.",
                       "Serve the curry over the rice."]),
        Recipe(id: "overnight-oats", name: "Overnight oats with berries", minutes: 5, servings: 2,
               tags: ["breakfast", "oats", "quick", "vegetarian"], tint: 0xE7DDF0,
               ingredients: [i("oats", "Rolled oats", "100 g"), i("milk", "Milk", "250 ml"), i("berries", "Mixed berries", "150 g"), i("honey", "Honey", "1 tbsp")],
               steps: ["In two jars or bowls, stir the oats into the milk until there are no dry pockets.",
                       "Stir half the honey through each, cover, and refrigerate for at least 6 hours or overnight. The oats soak up the milk and soften.",
                       "In the morning, stir well. If it's thicker than you like, loosen with a splash of milk.",
                       "Top with the berries and a final drizzle of honey. Eat cold, or warm for 1 minute in the microwave if you prefer."]),
        Recipe(id: "yogurt-bowl", name: "Yogurt, honey and walnut bowl", minutes: 5, servings: 2,
               tags: ["breakfast", "yogurt", "quick", "vegetarian", "mediterranean"], tint: 0xF4EBDD,
               ingredients: [i("yogurt", "Greek yogurt", "300 g"), i("honey", "Honey", "2 tbsp"), i("walnuts", "Walnuts", "40 g")],
               steps: ["Toast the walnuts in a dry frying pan over medium heat for 3–4 minutes, shaking the pan, until they smell nutty. Let them cool for a minute, then roughly chop.",
                       "Stir the yogurt until smooth and spoon it into two bowls.",
                       "Scatter the walnuts over the yogurt and drizzle each bowl with a tablespoon of honey."]),
        Recipe(id: "hummus-wraps", name: "Hummus and veggie wraps", minutes: 10, servings: 2,
               tags: ["lunch", "vegetarian", "quick", "mediterranean"], tint: 0xE3E8CF,
               ingredients: [i("tortillas", "Tortillas", "2"), i("hummus", "Hummus", "4 tbsp"), i("spinach", "Spinach", "1 handful"), i("feta", "Feta", "40 g"), i("cucumber", "Cucumber", "1")],
               steps: ["Warm the tortillas one at a time in a dry pan for about 20 seconds a side, so they fold without cracking.",
                       "Slice the cucumber into thin sticks. Rinse and dry the spinach.",
                       "Spread 2 tablespoons of hummus over each tortilla, leaving a 2 cm border.",
                       "Lay the spinach across the lower third, then the cucumber, then crumble the feta on top. Season with pepper.",
                       "Fold in the sides, then roll up tightly from the bottom. Cut each wrap in half on the diagonal."]),
        Recipe(id: "lemony-pasta", name: "Lemony garlic pasta", minutes: 20, servings: 2,
               tags: ["lemon", "pasta", "garlic", "vegetarian", "quick", "mediterranean"], tint: 0xF6EBB4,
               ingredients: [i("pasta", "Spaghetti", "200 g"), i("lemon", "Lemon", "1"), i("garlic", "Garlic", "3 cloves"), i("parmesan", "Parmesan", "40 g"), i("olive-oil", "Olive oil", "3 tbsp")],
               steps: ["Bring a large pot of water to the boil and salt it well. Cook the spaghetti for 1 minute less than the packet says.",
                       "Meanwhile, slice the garlic thinly. Finely grate the zest from the lemon, then juice it. Finely grate the parmesan.",
                       "Warm the oil in a large frying pan over low heat. Add the garlic and cook gently for 2–3 minutes, until pale golden. Don't let it brown or it turns bitter.",
                       "Before draining the pasta, scoop out a mug of the cooking water.",
                       "Add the pasta to the garlic pan with the lemon zest, half the juice and a small ladle of pasta water. Toss over low heat for 1 minute.",
                       "Take the pan off the heat and add the parmesan a handful at a time, tossing and adding splashes of pasta water until the sauce coats the strands and looks glossy.",
                       "Taste and add more lemon juice, salt and plenty of black pepper."]),
        Recipe(id: "black-bean-tacos", name: "Black bean tacos with lime slaw", minutes: 25, servings: 2,
               tags: ["mexican", "vegetarian", "beans", "lime", "quick"], tint: 0xD9E6D2,
               ingredients: [i("black-beans", "Black beans", "1 can"), i("tortillas", "Tortillas", "6"), i("cabbage", "Red cabbage", "1/4"), i("limes", "Limes", "2"), i("feta", "Feta", "40 g")],
               steps: ["Shred the cabbage as thinly as you can. Toss with the juice of one lime and a pinch of salt and set aside to soften while you cook.",
                       "Drain and rinse the black beans. Warm them in a small pan with a splash of water, a pinch of salt and the juice of half a lime for 5 minutes, lightly mashing about a third of them.",
                       "Warm the tortillas in a dry pan for 30 seconds a side, then wrap them in a clean tea towel to keep them soft.",
                       "Cut the remaining lime half into wedges and crumble the feta.",
                       "Fill each tortilla with beans, a pile of slaw and some feta. Serve with lime wedges to squeeze over."]),
        Recipe(id: "tomato-soup", name: "Roasted tomato soup and grilled cheese", minutes: 40, servings: 2,
               tags: ["soup", "comfort", "vegetarian"], tint: 0xF3C9B8,
               ingredients: [i("tomatoes", "Canned tomatoes", "2 cans"), i("onion", "Onion", "1"), i("garlic", "Garlic", "2 cloves"), i("bread", "Sourdough", "4 slices"), i("cheddar", "Cheddar", "80 g")],
               steps: ["Heat the oven to 200°C (400°F). Cut the onion into wedges and leave the garlic cloves whole in their skins.",
                       "Toss the onion and garlic with a tablespoon of oil and a pinch of salt on a tray and roast for 20 minutes, until soft and charred at the edges.",
                       "Squeeze the garlic from its skins into a pot with the onion. Add the tomatoes and 250 ml water, bring to a simmer and cook for 15 minutes.",
                       "Blend until smooth, carefully, as it's hot. Taste and season with salt and pepper; add a splash of water if it's too thick.",
                       "While the soup simmers, grate the cheddar and sandwich it between the sourdough slices. Brush the outsides lightly with oil.",
                       "Cook the sandwiches in a frying pan over medium-low heat for 3–4 minutes a side, pressing gently, until golden and the cheese has melted.",
                       "Cut the sandwiches in half and serve with the hot soup for dipping."]),
        Recipe(id: "fried-rice", name: "Egg fried rice with peas", minutes: 15, servings: 2,
               tags: ["lunch", "rice", "eggs", "quick"], tint: 0xF1E2B8,
               ingredients: [i("rice", "Cooked rice", "2 cups"), i("eggs", "Eggs", "2"), i("peas", "Frozen peas", "1 cup"), i("soy-sauce", "Soy sauce", "2 tbsp"), i("scallions", "Scallions", "2")],
               steps: ["Use rice cooked earlier and chilled: fresh rice turns mushy. Break up any clumps with your fingers.",
                       "Slice the scallions, keeping the white and green parts separate. Beat the eggs with a pinch of salt.",
                       "Heat a tablespoon of oil in a large frying pan or wok over high heat. Pour in the eggs, stir for 30–60 seconds until just set, then tip onto a plate.",
                       "Add another tablespoon of oil and the scallion whites. Stir for 30 seconds, then add the rice and spread it out. Leave it for 1 minute to crisp, then stir-fry for 3 minutes.",
                       "Add the frozen peas and stir-fry for 2 minutes until hot.",
                       "Pour the soy sauce around the edge of the pan so it sizzles, then toss everything together. Return the eggs, breaking them up.",
                       "Finish with the scallion greens and serve straight away."]),
        Recipe(id: "lemon-shakshuka", name: "Lemony greens shakshuka", minutes: 30, servings: 2,
               tags: ["eggs", "spinach", "lemon", "vegetarian", "mediterranean"], tint: 0xD6E7C4,
               ingredients: [i("eggs", "Eggs", "4"), i("spinach", "Spinach", "150 g"), i("lemon", "Lemon", "1"), i("onion", "Onion", "1"), i("feta", "Feta", "60 g"), i("garlic", "Garlic", "2 cloves")],
               steps: ["Thinly slice the onion and garlic. Finely grate the zest from the lemon, then cut it in half.",
                       "Warm 2 tablespoons of oil in a wide lidded frying pan over medium heat. Cook the onion with a pinch of salt for 6–8 minutes until soft, then add the garlic for 1 minute.",
                       "Add the spinach in handfuls, stirring until it wilts, about 3 minutes. Stir in the lemon zest, salt and pepper, and spread it evenly over the pan.",
                       "Make 4 hollows in the greens with the back of a spoon and crack an egg into each. Season the eggs with a little salt.",
                       "Cover and cook over medium-low heat for 5–7 minutes, until the whites are set and the yolks are still runny.",
                       "Take off the heat, crumble the feta over the top and squeeze over the juice of half the lemon. Serve from the pan with bread if you like."]),
        Recipe(id: "berry-porridge", name: "Oat porridge with berries and honey", minutes: 10, servings: 2,
               tags: ["breakfast", "vegetarian", "vegan", "quick"], tint: 0xE6DCEE,
               ingredients: [i("oats", "Rolled oats", "1 cup"), i("berries", "Berries", "1 cup"), i("honey", "Honey", "1 tbsp")],
               steps: ["Put the oats in a small pan with 2 cups of water and a pinch of salt.",
                       "Bring to a simmer over medium heat, then turn it down and cook for 5 minutes, stirring often, until thick and creamy. Add a splash more water if it gets too stiff.",
                       "Take off the heat and let it stand for 1 minute.",
                       "Spoon into bowls, top with the berries and drizzle with honey."]),
        // Snacks: small, quick, mostly from the pantry
        Recipe(id: "yogurt-berries", name: "Greek yogurt with berries and honey", minutes: 5, servings: 2,
               tags: ["snack", "vegetarian", "quick"], tint: 0xE8DDF0,
               ingredients: [i("yogurt", "Greek yogurt", "300 g"), i("berries", "Berries", "1 cup"), i("honey", "Honey", "1 tbsp")],
               steps: ["Rinse the berries and pat them dry. Halve any large strawberries.",
                       "Stir the yogurt until smooth and spoon it into two bowls.",
                       "Top with the berries and drizzle with honey."]),
        Recipe(id: "hummus-veg", name: "Hummus with carrot and cucumber sticks", minutes: 5, servings: 2,
               tags: ["snack", "vegetarian", "quick"], tint: 0xEFE3C8,
               ingredients: [i("hummus", "Hummus", "1/2 tub"), i("carrots", "Carrots", "2"), i("cucumber", "Cucumber", "1/2")],
               steps: ["Peel the carrots. Cut the carrots and cucumber into sticks about 8 cm long and 1 cm thick.",
                       "Spoon the hummus into a small bowl and swirl the top with the back of the spoon.",
                       "Arrange the sticks around the bowl for dipping."]),
        Recipe(id: "apple-peanut-butter", name: "Apple slices with peanut butter", minutes: 5, servings: 2,
               tags: ["snack", "vegetarian", "quick", "kid-friendly"], tint: 0xF4E6C2,
               ingredients: [i("apples", "Apples", "2"), i("peanut-butter", "Peanut butter", "3 tbsp")],
               steps: ["Wash the apples. Cut each into quarters, cut out the core, then slice each quarter into 2–3 wedges.",
                       "If they'll sit for a while, toss the slices with a squeeze of lemon so they don't brown.",
                       "Spoon the peanut butter into a small bowl and serve with the apple slices for dipping."]),
        Recipe(id: "honey-oat-bites", name: "Honey oat bites", minutes: 15, servings: 4,
               tags: ["snack", "vegetarian", "kid-friendly"], tint: 0xEDE0CC,
               ingredients: [i("oats", "Rolled oats", "1 cup"), i("honey", "Honey", "3 tbsp"), i("walnuts", "Walnuts", "1/3 cup")],
               steps: ["Chop the walnuts very finely, almost to crumbs.",
                       "Warm the honey for 20 seconds in the microwave or a small pan so it's runny.",
                       "Stir the oats, walnuts and a pinch of salt into the warm honey until every oat is coated.",
                       "Take tablespoonfuls and squeeze them firmly in your hands, then roll into balls. Wet hands help stop sticking.",
                       "Chill on a plate for at least 10 minutes to firm up. Keep any extras in the fridge for up to 5 days."]),
        Recipe(id: "roasted-chickpeas", name: "Crispy roasted chickpeas", minutes: 25, servings: 2,
               tags: ["snack", "vegetarian", "vegan"], tint: 0xF0DDBE,
               ingredients: [i("chickpeas", "Chickpeas", "1 can"), i("olive-oil", "Olive oil", "1 tbsp"), i("oregano", "Dried oregano", "1 tsp")],
               steps: ["Heat the oven to 200°C (400°F).",
                       "Drain and rinse the chickpeas, then dry them really well with a clean tea towel. Rub off any loose skins: dry chickpeas get crisp.",
                       "Toss with the oil, oregano and half a teaspoon of salt, and spread on a tray in one layer.",
                       "Roast for 20–25 minutes, shaking the tray halfway, until golden and crunchy. Listen for a rattle when you shake them.",
                       "Cool on the tray for 5 minutes; they crisp up more as they cool."]),
        // Vegan dinners, so a vegan household gets more than one
        Recipe(id: "tofu-stir-fry", name: "Crispy tofu and broccoli stir-fry", minutes: 25, servings: 2,
               tags: ["tofu", "broccoli", "rice", "vegan", "vegetarian", "quick"], tint: 0xE3EBD0,
               ingredients: [i("tofu", "Firm tofu", "400 g"), i("broccoli", "Broccoli", "1 head"), i("rice", "Rice", "150 g"), i("soy-sauce", "Soy sauce", "3 tbsp"), i("garlic", "Garlic", "2 cloves"), i("scallions", "Scallions", "3")],
               steps: ["Rinse the rice, cover with 300 ml water and a pinch of salt, bring to the boil, then cover and cook on low for 12 minutes.",
                       "Meanwhile, drain the tofu, press it between clean tea towels for 5 minutes, and cut it into 2 cm cubes. Cut the broccoli into small florets and slice the garlic and scallions.",
                       "Heat 2 tablespoons of oil in a large frying pan over medium-high heat. Fry the tofu for 8–10 minutes, turning every couple of minutes, until golden and crisp on most sides. Tip onto a plate.",
                       "Add a splash more oil and the broccoli with 3 tablespoons of water. Stir-fry for 4 minutes until bright green and just tender, then add the garlic for 30 seconds.",
                       "Return the tofu, pour in the soy sauce and toss for 1 minute until everything is glossy.",
                       "Serve over the rice with the scallions scattered on top."]),
        Recipe(id: "lentil-soup", name: "Red lentil and carrot soup", minutes: 30, servings: 3,
               tags: ["soup", "lentils", "vegan", "vegetarian", "comfort", "one-pot"], tint: 0xF6DCC3,
               ingredients: [i("lentils", "Red lentils", "200 g"), i("carrots", "Carrots", "2"), i("onion", "Onion", "1"), i("garlic", "Garlic", "2 cloves"), i("tomatoes", "Canned tomatoes", "1 can"), i("cumin", "Ground cumin", "1 tsp")],
               steps: ["Finely chop the onion and garlic, and peel and dice the carrots.",
                       "Warm 2 tablespoons of oil in a large pot over medium heat. Cook the onion and carrots with a pinch of salt for 6–8 minutes until soft, then stir in the garlic and cumin for 1 minute.",
                       "Rinse the lentils and add them with the tomatoes and 900 ml water. Bring to the boil, then simmer for 18–20 minutes, stirring now and then, until the lentils have collapsed.",
                       "Blend about half the soup for a creamy texture, or leave it chunky. Add a splash of water if it's too thick.",
                       "Taste and season with salt and pepper before serving."]),
        Recipe(id: "bean-chili", name: "Black bean and sweet corn chili", minutes: 30, servings: 3,
               tags: ["mexican", "black-beans", "vegan", "vegetarian", "one-pot"], tint: 0xE9D2C8,
               ingredients: [i("black-beans", "Black beans", "2 cans"), i("tomatoes", "Canned tomatoes", "1 can"), i("corn", "Sweet corn", "1 can"), i("onion", "Onion", "1"), i("garlic", "Garlic", "2 cloves"), i("chili-powder", "Chili powder", "2 tsp"), i("limes", "Limes", "1")],
               steps: ["Finely chop the onion and garlic. Drain and rinse the beans and corn.",
                       "Warm 2 tablespoons of oil in a large pot over medium heat. Cook the onion with a pinch of salt for 6–8 minutes until soft, then add the garlic and chili powder for 1 minute, stirring.",
                       "Add the beans, corn, tomatoes and 150 ml water. Bring to a simmer and cook for 15 minutes, stirring now and then, until thick.",
                       "Lightly mash a few of the beans against the side of the pot to thicken it more.",
                       "Squeeze in the juice of half the lime, taste for salt, and serve with the rest of the lime in wedges."]),
    ]

    /// Grandma's secret recipes: not in the recipe book until the household unlocks them with sticker points
    static let secretRecipes: [Recipe] = [
        Recipe(id: "sunday-sauce", name: "Grandma's Sunday tomato sauce", minutes: 75, servings: 4,
               tags: ["pasta", "italian", "comfort", "vegetarian", "vegan", "secret"], tint: 0xF2C9B8,
               ingredients: [i("tomatoes", "Canned whole tomatoes", "2 cans"), i("onion", "Onion", "1"), i("garlic", "Garlic", "4 cloves"), i("carrots", "Carrots", "1"), i("basil", "Fresh basil", "1 bunch"), i("pasta", "Rigatoni", "400 g")],
               steps: ["Finely chop the onion and garlic, and grate the carrot. The carrot melts into the sauce and takes the edge off the tomatoes, so you never need sugar.",
                       "Warm 4 tablespoons of oil in a heavy pot over medium-low heat. Cook the onion and carrot with a pinch of salt for 10 minutes, stirring now and then, until soft and sweet but not browned.",
                       "Add the garlic and cook for 1 minute. Tip in the tomatoes, crushing each one with your hand as it goes in, then swirl half a can of water round each can and add that too.",
                       "Tear in half the basil, stems and all. Bring to a bubble, then turn the heat to its lowest and simmer with the lid ajar for 50 minutes, stirring every 10 minutes so it doesn't catch, until thick and glossy.",
                       "With 15 minutes to go, bring a big pot of well-salted water to the boil and cook the rigatoni 1 minute less than the packet says. Save a mug of the pasta water, then drain.",
                       "Fish out the basil stems, taste the sauce and add salt. Toss the pasta into the sauce over low heat with a splash of pasta water for 1 minute, until every tube is coated.",
                       "Serve with the rest of the basil torn over the top."]),
        Recipe(id: "chicken-dumplings", name: "Grandma's chicken and dumplings", minutes: 60, servings: 4,
               tags: ["chicken", "comfort", "soup", "one-pot", "secret"], tint: 0xF3E3C3,
               ingredients: [i("chicken", "Chicken thighs", "500 g"), i("carrots", "Carrots", "2"), i("onion", "Onion", "1"), i("celery", "Celery", "2 sticks"), i("flour", "Plain flour", "200 g"), i("milk", "Milk", "150 ml"), i("butter", "Butter", "40 g")],
               steps: ["Dice the onion, carrots and celery. Cut the chicken into 3 cm pieces and season with salt and pepper.",
                       "Melt half the butter in a large pot over medium heat. Cook the vegetables with a pinch of salt for 8 minutes until soft.",
                       "Add the chicken and 1.2 litres of water. Bring to the boil, then simmer gently with the lid on for 25 minutes, until the chicken is cooked through (75°C / 165°F inside).",
                       "Meanwhile, make the dumplings: mix the flour, 2 teaspoons of baking powder and half a teaspoon of salt, rub in the rest of the butter, then stir in the milk to a soft, sticky dough. Don't overmix.",
                       "Taste the broth and season. Drop in heaped tablespoons of dough, spaced apart, cover, and simmer for 15 minutes without lifting the lid, until the dumplings are puffed and cooked through.",
                       "Ladle into bowls with two or three dumplings each."]),
        Recipe(id: "apple-baked-oats", name: "Grandma's apple cinnamon baked oats", minutes: 40, servings: 4,
               tags: ["breakfast", "oats", "vegetarian", "secret"], tint: 0xEED9C4,
               ingredients: [i("oats", "Rolled oats", "200 g"), i("apples", "Apples", "2"), i("milk", "Milk", "450 ml"), i("eggs", "Eggs", "2"), i("honey", "Honey", "3 tbsp"), i("cinnamon", "Ground cinnamon", "2 tsp")],
               steps: ["Heat the oven to 190°C (375°F) and grease a 20 cm baking dish.",
                       "Core and dice the apples. Scatter half over the bottom of the dish.",
                       "In a bowl, whisk the milk, eggs, honey, cinnamon and a pinch of salt, then stir in the oats and leave for 5 minutes to soak.",
                       "Pour the oats over the apples, spread level and scatter the rest of the apple on top.",
                       "Bake for 30 minutes, until set in the middle and golden at the edges. Rest 5 minutes before spooning out; it keeps for 3 days in the fridge."]),
        Recipe(id: "lemon-drizzle", name: "Grandma's lemon drizzle loaf", minutes: 70, servings: 8,
               tags: ["snack", "baking", "lemon", "vegetarian", "secret"], tint: 0xF6EAB0,
               ingredients: [i("butter", "Soft butter", "175 g"), i("sugar", "Sugar", "250 g"), i("eggs", "Eggs", "3"), i("flour", "Self-raising flour", "175 g"), i("lemon", "Lemons", "2"), i("milk", "Milk", "3 tbsp")],
               steps: ["Heat the oven to 180°C (350°F). Line a 900 g (2 lb) loaf tin with baking paper.",
                       "Beat the butter with 175 g of the sugar for 3 minutes until pale and fluffy. Beat in the eggs one at a time, then the zest of both lemons.",
                       "Fold in the flour and the milk until just smooth, and scrape into the tin.",
                       "Bake for 45–50 minutes, until risen, golden, and a skewer in the middle comes out clean.",
                       "Meanwhile, stir the juice of both lemons into the rest of the sugar. It should stay gritty.",
                       "While the loaf is still hot in its tin, prick it all over with the skewer and spoon the lemon sugar over. Leave to cool completely in the tin: the drizzle sets into a crackly top."]),
    ]

    /// The household's stand-ins (`AppStore` keeps this in step with its saved data). Every recipe looked
    /// up by id comes back with them applied.
    static var substitutions: [Substitution] = []

    static func recipe(_ id: String) -> Recipe? { (baseRecipes + secretRecipes).first { $0.id == id }.map(adapted) }

    /// A recipe with the household's substitutions made: the ingredient swapped, and the name and steps
    /// rewritten ("Miso-glazed tofu and rice", "brush the glaze over the tofu")
    static func adapted(_ r: Recipe) -> Recipe { scaled(substituted(r, using: substitutions)) }

    static func substituted(_ r: Recipe, using substitutions: [Substitution]) -> Recipe {
        let subs = substitutions.filter { s in s.covers(r.id) && r.ingredients.contains { $0.key == s.ingredient } }
        guard !subs.isEmpty else { return r }
        var name = r.name, steps = r.steps, ingredients = r.ingredients, tags = r.tags
        for sub in subs {
            guard let i = ingredients.firstIndex(where: { $0.key == sub.ingredient }) else { continue }
            let old = ingredients[i]
            let measured = old.qty.range(of: #"\d\s*(g|kg|ml|l|cup|cups|tbsp|tsp|can|cans)\b"#, options: .regularExpression) != nil
            ingredients[i] = RecipeIngredient(key: sub.substituteKey, name: sub.with.capitalizedFirst, qty: measured ? old.qty : (standIn[sub.substituteKey] ?? "For \(r.servings)"))
            // The words the recipe uses for it: "Salmon fillets", "salmon fillets", "salmon"
            let words = [old.name.lowercased(), old.key.replacingOccurrences(of: "-", with: " ")].uniqued().sorted { $0.count > $1.count }
            let swap = { (text: String) -> String in
                var out = text
                for w in words {
                    out = out.replacingOccurrences(of: #"\b\#(NSRegularExpression.escapedPattern(for: w))(s)?\b"#, with: sub.with.lowercased(), options: [.regularExpression, .caseInsensitive])
                }
                return out.capitalizedFirst
            }
            tags.removeAll { $0 == sub.ingredient } // tofu miso isn't a salmon dish any more
            name = swap(name)
            steps = steps.map(swap)
        }
        return Recipe(id: r.id, name: name, minutes: r.minutes, servings: r.servings, tags: tags, tint: r.tint, ingredients: ingredients, steps: steps)
    }

    /// How many the household cooks for (`AppStore` keeps it in step with the profile); nil before onboarding
    static var people: Int?

    /**
     * Ingredient amounts scaled from the recipe's servings to the household ("For 1": 150 g → 80 g,
     * 2 tbsp → 1 tbsp, 1 can → ½ can). Weights round to 10 g, spoons and cups to a quarter, cans and
     * slices to a half; things counted whole (eggs, lemons, cloves) never go below one. Steps keep the
     * written amounts; Cook says so.
     */
    static func scaled(_ r: Recipe) -> Recipe {
        guard let people, people != r.servings, r.scaledFrom == nil else { return r }
        let f = Double(people) / Double(r.servings)
        let ingredients = r.ingredients.map { RecipeIngredient(key: $0.key, name: $0.name, qty: scaleQty($0.qty, f)) }
        return Recipe(id: r.id, name: r.name, minutes: r.minutes, servings: people, tags: r.tags, tint: r.tint,
                      ingredients: ingredients, steps: r.steps, scaledFrom: r.servings)
    }

    static func scaleQty(_ qty: String, _ f: Double) -> String {
        let parts = qty.split(separator: " ", maxSplits: 1).map(String.init)
        guard let first = parts.first else { return qty }
        let n: Double
        if first.contains("/") {
            let nd = first.split(separator: "/").compactMap { Double($0) }
            guard nd.count == 2, nd[1] != 0 else { return qty }
            n = nd[0] / nd[1]
        } else if let v = Double(first) { n = v } else { return qty } // "For 2", "a handful"
        let unit = parts.count > 1 ? parts[1] : ""
        let v = n * f
        let out: Double
        switch unit {
        case "g", "ml": out = max(10, (v / 10).rounded() * 10)
        case "tbsp", "tsp", "cup", "cups": out = max(0.25, (v * 4).rounded() / 4)
        case "can", "cans", "slices", "tub", "head": out = max(0.5, (v * 2).rounded() / 2)
        default: out = max(1, v.rounded()) // eggs, lemons, cloves, handfuls
        }
        var u = unit
        if out <= 1, u.hasSuffix("s"), ["cans", "cups", "slices", "cloves"].contains(u) { u.removeLast() }
        if out > 1, ["can", "cup", "slice", "clove"].contains(u) { u += "s" }
        return u.isEmpty ? amount(out) : "\(amount(out)) \(u)"
    }

    /// 0.5 → "½", 1.25 → "1¼", 3 → "3"
    private static func amount(_ v: Double) -> String {
        let whole = Int(v), frac = v - Double(whole)
        let glyph = abs(frac - 0.25) < 0.01 ? "¼" : abs(frac - 0.5) < 0.01 ? "½" : abs(frac - 0.75) < 0.01 ? "¾" : ""
        if glyph.isEmpty { return "\(Int(v.rounded()))" }
        return whole == 0 ? glyph : "\(whole)\(glyph)"
    }

    /// Amounts for common stand-ins when the original was counted ("2 fillets"), not weighed
    private static let standIn = ["tofu": "400 g", "chicken": "300 g", "chickpeas": "1 can", "black-beans": "1 can", "eggs": "4", "mushrooms": "250 g"]

    /// Roughly how many days something keeps once it's home; nil for cupboard staples
    static func shelfLife(_ key: String) -> Int? {
        switch key {
        case "salmon", "chicken", "tuna", "cod", "shrimp": 2
        case "spinach", "berries", "bread", "scallions": 4
        case "milk", "yogurt", "tofu", "cucumber", "green-beans", "broccoli", "hummus", "tortillas": 7
        case "feta", "limes", "lemon", "cabbage", "eggs": 14
        case "apples", "carrots", "cheddar", "parmesan", "potatoes": 21
        default: key.hasPrefix("sub-") ? 5 : nil
        }
    }

    /// An ingredient's display name from its key, if any recipe uses it
    static func ingredientName(_ key: String) -> String? {
        recipes.lazy.flatMap(\.ingredients).first { $0.key == key }?.name
    }
    /// The ingredient key a typed word means ("mushroom", "Spinach", "soy sauce"), if any recipe uses it
    static func ingredientKey(matching text: String, exact: Bool = false) -> String? {
        let t = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > 2 else { return nil }
        let ingredients = (baseRecipes + secretRecipes).lazy.flatMap(\.ingredients)
        let match = ingredients.first {
            $0.name.lowercased() == t || $0.key == t || $0.key.replacingOccurrences(of: "-", with: " ") == t
        }
        if exact || match != nil { return match?.key }
        return ingredients.first { i in
            let name = i.name.lowercased(), key = i.key.replacingOccurrences(of: "-", with: " ")
            return name.hasPrefix(t) || key.hasPrefix(t) || t.hasPrefix(key)
        }?.key
    }
    static func deal(_ key: String) -> Deal? { deals.first { $0.key == key } }

    /// The sample household's pantry. Days are counted from today, so spoilage looks right on any day the app is opened.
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

    /// Debug only: `-sample YES` skips onboarding with this household
    static let sampleProfile = Profile(
        people: 2, meals: [.breakfast, .lunch, .dinner], likes: ["lemon", "mediterranean", "quick", "vegetarian"],
        avoid: ["mushrooms"], busyDays: [1, 3], busyMinutes: 30,
        ratings: ["lemony-pasta": 5, "black-bean-tacos": 4, "tomato-soup": 3], budget: 90,
        notes: ["Weeknights are rushed; weekends have time to cook"])
}
