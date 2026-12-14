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
        case differentCities, tooSpreadOut, unconfirmedCity, demo
    }

    let coordinate: CLLocationCoordinate2D
    let reason: Reason

    static func resolve(_ members: [CrewMemberLocation]) -> Self {
        let ready = members.filter(\.ready)
        guard let host = ready.first(where: \.isHost)?.sharedCoordinate else {
            return Self(coordinate: CLLocationCoordinate2D(latitude: 32.3215, longitude: 34.8532), reason: .demo)
        }
        guard let city = ready.first?.city, ready.allSatisfy({ $0.city != nil && $0.sharedCoordinate != nil }),
              let center = PlacePicker.centroid(of: ready) else {
            return Self(coordinate: host, reason: .unconfirmedCity)
        }
        guard ready.allSatisfy({ $0.city == city }) else {
            return Self(coordinate: host, reason: .differentCities)
        }
        let midpoint = CLLocation(latitude: center.latitude, longitude: center.longitude)
        for point in ready.compactMap(\.sharedCoordinate) {
            let location = CLLocation(latitude: point.latitude, longitude: point.longitude)
            if midpoint.distance(from: location) > 40_000 {
                return Self(coordinate: host, reason: .tooSpreadOut)
            }
        }
        return Self(coordinate: center, reason: .midpoint(count: ready.count, city: city.locality))
    }

    #if DEBUG
    var label: String {
        switch reason {
        case let .midpoint(count, city): "Midpoint of \(count) in \(city)"
        case .differentCities: "Host location: crew in different cities"
        case .tooSpreadOut: "Host location: crew too spread out"
        case .unconfirmedCity: "Host location: city unconfirmed"
        case .demo: "Demo location: Netanya"
        }
    }
    #endif
}
