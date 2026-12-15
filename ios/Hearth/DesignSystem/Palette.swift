import SwiftUI

/*
 * Hearth's colours start from Grandma: an indigo hat and glasses, a magenta face, white eyes.
 * Colours are flat and saturated; depth comes from soft shadows on white objects (Surface.swift),
 * never from gradients on colour.
 *
 * Rules
 * - Indigo is the ink and the action colour. Text is indigo, never black, and never gray: hierarchy
 *   comes from size and weight. Main buttons are indigo with white text (10.7:1).
 * - Magenta is Grandma's alone. She is the only magenta thing on screen, which is what makes her pop.
 *   Her pale tint, blush, means "Grandma is talking": her suggestions and chat bubbles.
 * - The page is a cool mist, not white or cream, so white cards lift off it without shadows.
 * - Sun, mint and tangerine carry meaning (deal, at home, use soon). Each has a pale tint for
 *   chip backgrounds, with indigo text on top (all above 8:1).
 */
enum Palette {
    // Grandma
    static let indigo = Color(hex: 0x2E3192)     // her hat and glasses; the app's ink (10.7:1 on white)
    static let magenta = Color(hex: 0xED1E79)    // her face
    static let indigoDeep = Color(hex: 0x1B1D5E)  // pressed and deep indigo

    // Supporting inks
    static let sun = Color(hex: 0xFFC83D)        // deals, savings, celebration
    static let mint = Color(hex: 0x1FB386)       // already at home, done, approved
    static let tangerine = Color(hex: 0xFF7A45)  // use soon, busy night
    static let tangerineDeep = Color(hex: 0xC2410C) // tangerine as text: busy day letters (4.9:1 on mist)

    // Pages
    static let mist = Color(hex: 0xF2F4F9)       // cool page colour (indigo on it is 9.7:1)
    static let night = Color(hex: 0x121436)      // indigo-black for dark mode
    static let nightCard = Color(hex: 0x1D2052)
}

/// What the views actually use. Each token picks the light or dark value by itself.
extension Color {
    static let hearthBackground = Color(light: Palette.mist, dark: Palette.night)
    static let hearthCard = Color(light: .white, dark: Palette.nightCard)
    static let hearthInk = Color(light: Palette.indigo, dark: Palette.mist)
    /// Main buttons and selection. In dark mode indigo would vanish into the page, so it flips to mist.
    static let hearthAction = Color(light: Palette.indigo, dark: Palette.mist)
    static let hearthOnAction = Color(light: .white, dark: Palette.indigo)
    /// Text for busy days in the week strips
    static let hearthBusy = Color(light: Palette.tangerineDeep, dark: Palette.tangerine)
    static let hearthLine = Color(light: Palette.indigo.opacity(0.12), dark: Color.white.opacity(0.12))

    // Tints for chips and quiet surfaces
    static let blush = Color(light: Color(hex: 0xFCE6F0), dark: Palette.magenta.opacity(0.22))
    static let lilac = Color(light: Color(hex: 0xE7E8F8), dark: Color(hex: 0x8F93FF).opacity(0.20))
    static let sunTint = Color(light: Color(hex: 0xFFF0C4), dark: Palette.sun.opacity(0.20))
    static let mintTint = Color(light: Color(hex: 0xD3F3E7), dark: Palette.mint.opacity(0.22))
    static let tangerineTint = Color(light: Color(hex: 0xFFE4D6), dark: Palette.tangerine.opacity(0.22))
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
    }
}
