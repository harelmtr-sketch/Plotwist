import CoreLocation

@MainActor
final class CityResolver {
    private let geocoder = CLGeocoder()
    private var cache: [String: CityKey] = [:]
    private var nextRequest = ContinuousClock.now

    func city(at point: CLLocationCoordinate2D) async -> CityKey? {
        // Share identical presets, but resolve each jittered coordinate separately.
        let key = "\(point.latitude),\(point.longitude)"
        if let cached = cache[key] { return cached }
        do {
            try await Task.sleep(until: nextRequest, clock: .continuous)
            nextRequest = .now + .seconds(1)
            let location = CLLocation(latitude: point.latitude, longitude: point.longitude)
            let result = try await geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "en_US"))
            guard let locality = result.first?.locality, let code = result.first?.isoCountryCode else { return nil }
            let city = CityKey(locality: locality, countryCode: code)
            cache[key] = city
            return city
        } catch {
            return nil
        }
    }
}
