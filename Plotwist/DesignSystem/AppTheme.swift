import SwiftUI

enum AppTheme {
    // Appearance is centralized so a future setting can supply a different scheme.
    static let appearance: ColorScheme = .light
    static let white = Color.white
    static let ink = Color(red: 23 / 255, green: 23 / 255, blue: 23 / 255)
    static let secondary = Color(red: 142 / 255, green: 142 / 255, blue: 147 / 255)
    static let neutral = Color(red: 243 / 255, green: 243 / 255, blue: 245 / 255)
    static let green = Color(red: 36 / 255, green: 138 / 255, blue: 61 / 255)
    static let softGreen = Color(red: 231 / 255, green: 245 / 255, blue: 235 / 255)
    static let red = Color(red: 171 / 255, green: 44 / 255, blue: 52 / 255)
    static let softRed = Color(red: 251 / 255, green: 232 / 255, blue: 234 / 255)
    static let gold = Color(red: 161 / 255, green: 124 / 255, blue: 53 / 255)
    static let spring = Animation.spring(response: 0.25, dampingFraction: 0.75)

    static func font(_ style: Font.TextStyle, weight: Font.Weight = .medium) -> Font {
        .system(style, design: .rounded, weight: weight)
    }
}
