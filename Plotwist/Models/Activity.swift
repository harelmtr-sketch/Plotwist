import MapKit

enum Budget: String, CaseIterable, Codable {
    case any = "Any", free = "Free", low = "Low", flexible = "Flexible"

    var hint: String? {
        switch self {
        case .any: nil
        case .free: "Free"
        case .low: "$"
        case .flexible: "$$"
        }
    }
}

struct Activity: Identifiable {
    enum Kind: String, CaseIterable {
        case coffee, bowling, nature, food, cinema, pool, beach, arcade
        case museum, theater, library, market, miniGolf = "mini-golf"

        static let outings = Activity.wheel.map(\.id) + [Self.museum, .theater, .library, .market, .miniGolf]

        var displayName: String {
            switch self {
            case .miniGolf: "Mini golf"
            case .pool: "Billiards"
            case .beach: "Beach"
            case .nature: "Park"
            default: rawValue.capitalized
            }
        }

        var search: (query: String, categories: [MKPointOfInterestCategory]) {
            return switch self {
            case .coffee: ("Cafe", [.cafe])
            case .bowling: ("Bowling", bowlingCategories)
            case .nature: ("Park", [.park, .nationalPark])
            case .food: ("Restaurant", [.restaurant])
            case .cinema: ("Movie theater", [.movieTheater])
            case .pool: ("Billiards pool hall", [])
            case .beach: ("Beach", [.beach])
            case .arcade: ("Video arcade", [])
            case .museum: ("Museum", [.museum])
            case .market: ("Farmers market", [.foodMarket])
            case .miniGolf: ("Miniature golf", miniGolfCategories)
            case .theater: ("Performing arts theater", [.theater])
            case .library: ("Public library", [.library])
            }
        }

        private var miniGolfCategories: [MKPointOfInterestCategory] {
            if #available(iOS 18, *) { return [.miniGolf] }
            return []
        }

        private var bowlingCategories: [MKPointOfInterestCategory] {
            if #available(iOS 18, *) { return [.bowling] }
            return []
        }

        var budgetHint: Budget {
            switch self {
            case .nature, .beach, .library: .free
            case .coffee, .food, .pool, .market: .low
            case .bowling, .cinema, .arcade, .theater, .museum, .miniGolf: .flexible
            }
        }
    }

    let id: Kind
    let name: String
    let emoji: String
    let color: UInt32
    let sampleDestination: String

    static let wheel: [Activity] = [
        Activity(id: .coffee, name: "Coffee", emoji: "☕", color: 0xB9C9F5, sampleDestination: "Juniper Coffee"),
        Activity(id: .bowling, name: "Bowling", emoji: "🎳", color: 0xDACAF1, sampleDestination: "Lucky Lane Bowling"),
        Activity(id: .nature, name: "Nature", emoji: "🌳", color: 0xF4CDAF, sampleDestination: "Cedar Loop Trail"),
        Activity(id: .food, name: "Food", emoji: "🍕", color: 0xF6E2A1, sampleDestination: "Corner Slice"),
        Activity(id: .cinema, name: "Cinema", emoji: "🎬", color: 0xB9DFD0, sampleDestination: "Moonlight Cinema"),
        Activity(id: .pool, name: "Pool / games", emoji: "🎱", color: 0xECC1D4, sampleDestination: "Side Pocket Billiards"),
        Activity(id: .beach, name: "Beach / outdoors", emoji: "🏖️", color: 0xC4DDF0, sampleDestination: "Seabreeze Beach"),
        Activity(id: .arcade, name: "Arcade", emoji: "🎮", color: 0xD5E5AE, sampleDestination: "Pixel Pier Arcade")
    ]
}

extension Activity.Kind {
    func accepts(name: String, category: MKPointOfInterestCategory?) -> Bool {
        if let category, !search.categories.isEmpty, !search.categories.contains(category) { return false }
        let words = name.lowercased().split { !$0.isLetter }
        switch self {
        case .bowling:
            return !words.contains("association")
        case .miniGolf:
            if #available(iOS 18, *), category == .miniGolf { return true }
            return words.contains("golf") && (words.contains("mini") || words.contains("miniature"))
        case .market:
            return category == .foodMarket && (words.contains("greenmarket") || words.contains("farmers") || words.contains("farmer"))
        case .museum, .theater, .library:
            return category != nil
        case .nature:
            // Providers also classify paved civic spaces as parks.
            return category != nil && !["square", "plaza", "piazza", "playground"].contains(words.last ?? "")
                && !words.suffix(2).elementsEqual(["dog", "run"])
        case .pool:
            return !words.contains("league") && (words.contains(where: { $0.hasPrefix("billiard") })
                || !Set(words).isDisjoint(with: ["snooker", "cue", "ביליארד", "סנוקר"])
                || (words.contains("pool") && !Set(words).isDisjoint(with: ["hall", "club", "bar"])))
        case .arcade:
            return category != .movieTheater
        default:
            return true
        }
    }
}
