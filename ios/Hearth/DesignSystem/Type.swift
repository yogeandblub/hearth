import SwiftUI

/*
 * Type: SF Pro (Apple's Helvetica-like sans) for everything you read, bold for headings.
 * SF Mono for data: minutes, prices, quantities, days left. Mono reads as "this is a fact", which keeps
 * the playful parts of the app (stickers, bursts) grounded. Every style is built on a text style, so it
 * grows with the user's Dynamic Type setting.
 */
extension Font {
    /// The one big line on a screen: the dish name on Tonight
    static let hearthHero = Font.system(.largeTitle).weight(.bold)
    /// Section and card headings
    static let hearthTitle = Font.system(.title2).weight(.bold)
    static let hearthHeadline = Font.system(.headline).weight(.semibold)
    static let hearthBody = Font.body
    static let hearthCaption = Font.footnote.weight(.medium)
    /// Small data labels: "20 MIN", "2 DAYS", "$0.50 OFF"
    static let hearthData = Font.system(.caption, design: .monospaced).weight(.medium)
    /// Big numbers: prices, counts
    static let hearthNumber = Font.system(.title2, design: .monospaced).weight(.semibold)
}

/**
 * The spacing scale. Every gap and padding between things in the app is one of these
 * (components keep their own inner padding: chips, buttons, bubbles, stickers).
 *
 * - xs 4: a title and its subtitle
 * - s 8: icon and label, chips in a row, a section title's extra lift
 * - m 12: between cards in a list, rows inside a card, buttons side by side
 * - l 16: between blocks on a screen and inside a card, compact card padding
 * - xl 20: screen edges and full card padding (the gutter)
 * - xxl 24: before a section title (m + its s), the end of a scroll
 * - xxxl 32: the end of a sheet
 */
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
    static let xxxl: CGFloat = 32
}

/// Spacing and corner radii, so every component agrees
enum Metrics {
    static let gutter: CGFloat = 20
    static let gap: CGFloat = 12
    static let cardRadius: CGFloat = 26
    static let controlRadius: CGFloat = 16
}
