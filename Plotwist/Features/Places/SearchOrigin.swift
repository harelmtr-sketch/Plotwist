import CoreLocation

struct CityKey: Equatable {
    let locality: String
    let countryCode: String
}

struct CrewMemberLocation {
    let isHost: Bool
    let ready: Bool
    let sharedCoordinate: CLLocationCoordinate2D?
    let city: CityKey?
}

struct SearchOrigin {
    enum Reason: Equatable {
        case midpoint(count: Int, city: String)
        case solo, guestLocationsUnavailable
        case differentCities, tooSpreadOut, unconfirmedCity, demo
    }

    let coordinate: CLLocationCoordinate2D
    let reason: Reason

    static func resolve(_ members: [CrewMemberLocation]) -> Self {
        let ready = members.filter(\.ready)
        guard let host = ready.first(where: \.isHost)?.sharedCoordinate else {
            return Self(coordinate: CLLocationCoordinate2D(latitude: 32.3215, longitude: 34.8532), reason: .demo)
        }
        let resolved = ready.filter { $0.sharedCoordinate != nil }
        guard resolved.count >= 2 else {
            return Self(coordinate: host, reason: ready.count == 1 ? .solo : .guestLocationsUnavailable)
        }
        guard let city = resolved.first?.city, resolved.allSatisfy({ $0.city != nil }),
              let center = PlacePicker.centroid(of: resolved) else {
            return Self(coordinate: host, reason: .unconfirmedCity)
        }
        guard resolved.allSatisfy({ $0.city == city }) else {
            return Self(coordinate: host, reason: .differentCities)
        }
        let midpoint = CLLocation(latitude: center.latitude, longitude: center.longitude)
        for point in resolved.compactMap(\.sharedCoordinate) {
            let location = CLLocation(latitude: point.latitude, longitude: point.longitude)
            if midpoint.distance(from: location) > 40_000 {
                return Self(coordinate: host, reason: .tooSpreadOut)
            }
        }
        return Self(coordinate: center, reason: .midpoint(count: resolved.count, city: city.locality))
    }

    #if DEBUG
    var label: String {
        switch reason {
        case let .midpoint(count, city): "Midpoint of \(count) in \(city)"
        case .solo: "Host location"
        case .guestLocationsUnavailable: "Host location (guest locations unavailable)"
        case .differentCities: "Host location: crew in different cities"
        case .tooSpreadOut: "Host location: crew too spread out"
        case .unconfirmedCity: "Host location: city unconfirmed"
        case .demo: "Demo location: Netanya"
        }
    }
    #endif
}
