import CoreLocation

@MainActor
final class HostLocation: NSObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var pending: CheckedContinuation<CLLocationCoordinate2D?, Never>?
    private var timeout: Task<Void, Never>?

    func coordinate() async -> CLLocationCoordinate2D? {
        await withCheckedContinuation { continuation in
            pending = continuation
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.delegate = self
            if manager.authorizationStatus == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                locationManagerDidChangeAuthorization(manager)
            }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pending != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined:
            return
        case .authorizedAlways, .authorizedWhenInUse:
            guard timeout == nil else { return }
            manager.requestLocation()
            timeout = Task {
                try? await Task.sleep(for: .seconds(10))
                if !Task.isCancelled { finish(nil) }
            }
        default:
            finish(nil)
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        finish(locations.last(where: { $0.horizontalAccuracy >= 0 })?.coordinate)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(nil)
    }

    private func finish(_ point: CLLocationCoordinate2D?) {
        timeout?.cancel()
        timeout = nil
        manager.stopUpdatingLocation()
        manager.delegate = nil
        pending?.resume(returning: point)
        pending = nil
    }
}
