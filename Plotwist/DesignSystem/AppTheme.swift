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

extension Activity.Kind {
    var artColor: Color {
        switch self {
        case .bowling: Color(hex: 0xFF5A5A)
        case .coffee: Color(hex: 0xC8966A)
        case .nature: Color(hex: 0x4CC97A)
        case .food: Color(hex: 0xFF9A3C)
        case .cinema: Color(hex: 0xB784FF)
        case .pool: Color(hex: 0x35C2B0)
        case .beach: Color(hex: 0x4AA8FF)
        case .arcade: Color(hex: 0xFF6FB5)
        case .museum: Color(hex: 0x8F9BFF)
        case .miniGolf: Color(hex: 0xA8E05F)
        case .market: Color(hex: 0xF0C65A)
        case .theater: Color(hex: 0xD88FE5)
        case .library: Color(hex: 0x65D6EA)
        }
    }
}

extension Color {
    static let floorLight = Color(hex: 0xF4E7CF)
    static let interior = Color(hex: 0x3A352D)
    static let sill = Color(hex: 0x7A705F)

    fileprivate init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
