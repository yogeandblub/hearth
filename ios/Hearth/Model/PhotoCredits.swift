import Foundation

/// Who took the sample recipe photos (`Assets.xcassets/Recipes`). CC BY needs credit, so they're listed in
/// Your kitchen under Photo credits, and in `ios/PHOTO_CREDITS.md`. Add a line whenever a photo is added.
struct PhotoCredit: Identifiable {
    var id: String { recipeId }
    let recipeId: String
    let title: String
    let creator: String
    let source: URL
    let license: String
    let licenseURL: URL
}

enum PhotoCredits {
    static let all: [PhotoCredit] = [
        PhotoCredit(recipeId: "apple-peanut-butter", title: "despite warning, eat peanut containing peanut butter (with honey crisp apple slices)", creator: "Crystl",
                    source: URL(string: "https://www.flickr.com/photos/10953991@N00/252041504")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "black-bean-tacos", title: "Black Bean Tacos (3)", creator: "TheHungryDudes",
                    source: URL(string: "https://www.flickr.com/photos/47854142@N04/5597022952")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "chickpea-curry", title: "Sweet potato, chickpea and spinach curry", creator: "chordmonkey",
                    source: URL(string: "https://www.flickr.com/photos/34046467@N06/3497938959")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "roasted-chickpeas", title: "5 roast chickpeas", creator: "jules:stonesoup",
                    source: URL(string: "https://www.flickr.com/photos/58367355@N00/6401523623")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "fried-rice", title: "egg & pea fried rice-2", creator: "jules:stonesoup",
                    source: URL(string: "https://www.flickr.com/photos/58367355@N00/16146282614")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "yogurt-berries", title: "yoghurt, strawberries, blueberries, granola", creator: "dailyfood",
                    source: URL(string: "https://www.flickr.com/photos/28970677@N04/2704159113")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "honey-oat-bites", title: "energy balls", creator: "anasegota",
                    source: URL(string: "https://www.flickr.com/photos/150121377@N03/34277553406")!, license: "CC0 1.0", licenseURL: URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")!),
        PhotoCredit(recipeId: "hummus-wraps", title: "Hummus wrap", creator: "goblinbox_(queen_of_ad_hoc_bento)",
                    source: URL(string: "https://www.flickr.com/photos/25977089@N00/9540273983")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "hummus-veg", title: "A close-up view of multiple small bowls filled with hummus and a colorful arrangement of sliced vegetables. The bowls contain vibrant strips of yellow, red, and green bell peppers, along with orange carrot sticks and green cucumber slices, all artfully arranged and sprinkled with a dusting of paprika.", creator: "Nilo Velez",
                    source: URL(string: "https://wordpress.org/photos/photo/53685c112c/")!, license: "CC0 1.0", licenseURL: URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")!),
        PhotoCredit(recipeId: "lemony-pasta", title: "[food] Egg And Lemon Spaghetti", creator: "David Jackmanson",
                    source: URL(string: "https://www.flickr.com/photos/58301516@N00/52443186194")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "lemon-shakshuka", title: "Green Shakshuka-", creator: "jules:stonesoup",
                    source: URL(string: "https://www.flickr.com/photos/58367355@N00/38771547941")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "miso-salmon", title: "113-365 Miso Salmon", creator: "elsie.hui",
                    source: URL(string: "https://www.flickr.com/photos/91188380@N05/9577987695")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "berry-porridge", title: "porridge!", creator: "my little red suitcase",
                    source: URL(string: "https://www.flickr.com/photos/76603286@N08/37685600346")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "overnight-oats", title: "Making overnight oats", creator: "joyosity",
                    source: URL(string: "https://www.flickr.com/photos/33993074@N00/14346587782")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "tomato-soup", title: "Grilled Cheese and Tomato Soup", creator: "neil conway",
                    source: URL(string: "https://www.flickr.com/photos/30934989@N06/5899244194")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "lemon-chicken", title: "Peruvian Garlic-Lime Chicken", creator: "andrusdevelopment",
                    source: URL(string: "https://www.flickr.com/photos/9020344@N02/5597919917")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "spinach-frittata", title: "Easy Spinach & Feta Frittata-3", creator: "jules:stonesoup",
                    source: URL(string: "https://www.flickr.com/photos/58367355@N00/23906770897")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "yogurt-bowl", title: "Chobani SoHo", creator: "missmeng",
                    source: URL(string: "https://www.flickr.com/photos/41720539@N03/8126264276")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "tofu-stir-fry", title: "Asian Inspired Dinner", creator: "Tobyotter",
                    source: URL(string: "https://www.flickr.com/photos/78428166@N00/8479801625")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "lentil-soup", title: "Red lentil soup", creator: "Ken_Mayer",
                    source: URL(string: "https://www.flickr.com/photos/14529688@N08/4306875314")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
        PhotoCredit(recipeId: "bean-chili", title: "Triple pepper black bean chili", creator: "leeleblanc",
                    source: URL(string: "https://www.flickr.com/photos/21369373@N00/8276754961")!, license: "CC BY 2.0", licenseURL: URL(string: "https://creativecommons.org/licenses/by/2.0/")!),
    ]
}
