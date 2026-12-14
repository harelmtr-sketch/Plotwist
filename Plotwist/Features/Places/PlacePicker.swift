import CoreLocation

enum TravelTime: String, CaseIterable {
    case any = "Any", fifteen = "15 minutes", thirty = "30 minutes"

    var minutes: Int { self == .fifteen ? 15 : 30 }
}

enum Transportation: String, CaseIterable {
    case any = "Any", walk = "Walk", transit = "Transit", drive = "Drive"

    var kilometersPerHour: Double {
        switch self {
        case .walk: 5
        case .transit: 15
        case .drive, .any: 30
        }
    }
}

enum PlacePicker {
    static func radius(minutes: Int, transportation: Transportation) -> Double {
        max(500, Double(minutes) * transportation.kilometersPerHour * 1_000 / 60)
    }

    static func centroid(of members: [CrewMemberLocation]) -> CLLocationCoordinate2D? {
        let points = members.filter(\.ready).compactMap(\.sharedCoordinate)
        guard !points.isEmpty else { return nil }
        let count = Double(points.count)
        return CLLocationCoordinate2D(
            latitude: points.reduce(0) { $0 + $1.latitude } / count,
            longitude: points.reduce(0) { $0 + $1.longitude } / count
        )
    }

    @MainActor static func eligible(_ places: [Place], radius: Double, excluding excluded: Set<String>) -> [Place] {
        var seen = excluded
        return places.filter { $0.distance <= radius && !excluded.contains($0.previousID) }
            .sorted { $0.distance < $1.distance }
            .filter { seen.insert($0.id).inserted }
    }

    static func category<R: RandomNumberGenerator>(in results: [[Place]], using random: inout R) -> Int? {
        results.indices.filter { !results[$0].isEmpty }.randomElement(using: &random)
    }

    static func candidate<R: RandomNumberGenerator>(from sorted: [Place], using random: inout R) -> Place? {
        sorted.prefix(5).randomElement(using: &random)
    }
}
