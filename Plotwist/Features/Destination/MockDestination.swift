import Foundation

struct MockDestination {
    let activity: Activity
    let travelMinutes: Int
    let price: String

    var photo: String { "destination-\(activity.id)" }

    init(index: Int) {
        activity = Activity.wheel[index]
        travelMinutes = [8, 16, 24, 12, 18, 14, 28, 20][index]
        price = ["$", "$$", "Free", "$", "$$", "$", "Free", "$$"][index]
    }

    static func historical(on date: Date, calendar: Calendar = .current) -> MockDestination {
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return MockDestination(index: day % Activity.wheel.count)
    }
}
