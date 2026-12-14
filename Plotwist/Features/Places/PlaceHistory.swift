import Foundation

struct PlaceHistory {
    private let defaults: UserDefaults
    private let visitsKey = "places.visits"
    private let dislikesKey = "places.dislikes"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private var visits: [String: Date] {
        defaults.dictionary(forKey: visitsKey) as? [String: Date] ?? [:]
    }

    private var dislikes: Set<String> {
        Set(defaults.stringArray(forKey: dislikesKey) ?? [])
    }

    private func recentVisits(at date: Date) -> [String: Date] {
        let cutoff = date.addingTimeInterval(-30 * 24 * 60 * 60)
        return visits.filter { $0.value > cutoff }
    }

    func excludedIDs(at date: Date = .now) -> Set<String> {
        dislikes.union(recentVisits(at: date).keys)
    }

    func visit(_ id: String, at date: Date = .now) {
        var recent = recentVisits(at: date)
        recent[id] = date
        defaults.set(recent, forKey: visitsKey)
    }

    func dislike(_ id: String) {
        defaults.set(Array(dislikes.union([id])), forKey: dislikesKey)
    }
}
