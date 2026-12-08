struct Activity: Identifiable {
    let id: String
    let name: String
    let emoji: String
    let color: UInt32
    let sampleDestination: String

    static let wheel: [Activity] = [
        Activity(id: "coffee", name: "Coffee", emoji: "☕", color: 0xB9C9F5, sampleDestination: "Juniper Coffee"),
        Activity(id: "bowling", name: "Bowling", emoji: "🎳", color: 0xDACAF1, sampleDestination: "Lucky Lane Bowling"),
        Activity(id: "nature", name: "Nature", emoji: "🌳", color: 0xF4CDAF, sampleDestination: "Cedar Loop Trail"),
        Activity(id: "food", name: "Food", emoji: "🍕", color: 0xF6E2A1, sampleDestination: "Corner Slice"),
        Activity(id: "cinema", name: "Cinema", emoji: "🎬", color: 0xB9DFD0, sampleDestination: "Moonlight Cinema"),
        Activity(id: "pool", name: "Pool / games", emoji: "🎱", color: 0xECC1D4, sampleDestination: "Side Pocket Billiards"),
        Activity(id: "beach", name: "Beach / outdoors", emoji: "🏖️", color: 0xC4DDF0, sampleDestination: "Seabreeze Beach"),
        Activity(id: "arcade", name: "Arcade", emoji: "🎮", color: 0xD5E5AE, sampleDestination: "Pixel Pier Arcade")
    ]
}
