#if DEBUG
import CoreLocation

struct DebugCity: Identifiable {
    let id: String
    let name: String
    let coordinate: CLLocationCoordinate2D

    init(_ id: String, _ name: String, _ latitude: Double, _ longitude: Double) {
        self.id = id
        self.name = name
        coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    static let presets = [
        DebugCity("telaviv", "Tel Aviv", 32.0809, 34.7806),
        DebugCity("netanya", "Netanya", 32.3215, 34.8532),
        DebugCity("newyork", "New York", 40.7580, -73.9855),
        DebugCity("london", "London", 51.5074, -0.1278),
        DebugCity("paris", "Paris", 48.8566, 2.3522),
        DebugCity("tokyo", "Tokyo", 35.6812, 139.7671),
        DebugCity("saopaulo", "São Paulo", -23.5505, -46.6333),
        DebugCity("sydney", "Sydney", -33.8688, 151.2093),
        DebugCity("berlin", "Berlin", 52.5200, 13.4050),
        DebugCity("zichron", "Zichron Yaakov", 32.5731, 34.9519)
    ]

    static func jitter(_ point: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        let distance = Double.random(in: 0...3_000) / 6_371_000
        let bearing = Double.random(in: 0..<(2 * .pi))
        let latitude = point.latitude * .pi / 180
        let newLatitude = asin(sin(latitude) * cos(distance) + cos(latitude) * sin(distance) * cos(bearing))
        let delta = atan2(sin(bearing) * sin(distance) * cos(latitude), cos(distance) - sin(latitude) * sin(newLatitude))
        let longitude = (point.longitude + delta * 180 / .pi + 540).truncatingRemainder(dividingBy: 360) - 180
        return CLLocationCoordinate2D(latitude: newLatitude * 180 / .pi, longitude: longitude)
    }
}

extension SessionStore {
    func seedDebugCrew(_ spec: String?) {
        guard participants.isEmpty, let parts = spec?.lowercased().split(separator: ":"), parts.count == 2,
              let city = DebugCity.presets.first(where: { $0.id == parts[0] }),
              let count = Int(parts[1]), (2...12).contains(count) else { return }
        startGroup()
        for _ in 1..<count {
            addDebugFriend(at: city.coordinate, ready: true)
        }
        toggleReadiness(Self.hostID)
    }
}
#endif
