import MapKit

// Keep the original MapKit item on the main actor for opening its place card.
@MainActor
struct Place: Identifiable {
    let id: String
    let name: String
    let distance: Double
    private let item: MKMapItem

    init?(item: MKMapItem, origin: CLLocation) {
        guard let name = item.name, !name.isEmpty else { return nil }
        let point = item.placemark.coordinate
        guard CLLocationCoordinate2DIsValid(point) else { return nil }
        id = Self.key(name, point)
        self.name = name
        self.item = item
        distance = origin.distance(from: CLLocation(latitude: point.latitude, longitude: point.longitude))
    }

    // Also honor history saved by builds that predate shared place keys.
    var previousID: String {
        if #available(iOS 18, *), let identifier = item.identifier { return identifier.rawValue }
        let lat = Int((coordinate.latitude * 10_000).rounded())
        let lon = Int((coordinate.longitude * 10_000).rounded())
        return "\(name.lowercased())|\(lat)|\(lon)"
    }

    var address: String { item.placemark.title ?? item.placemark.locality ?? name }
    var timeZone: TimeZone? { item.timeZone ?? item.placemark.timeZone }
    var coordinate: CLLocationCoordinate2D { item.placemark.coordinate }

    private static func key(_ name: String, _ point: CLLocationCoordinate2D) -> String {
        name.lowercased() + String(format: "|%.4f|%.4f", locale: Locale(identifier: "en_US_POSIX"),
                                  point.latitude, point.longitude)
    }

    init(name: String, point: CLLocationCoordinate2D, distance: Double) {
        self.name = name
        self.distance = distance
        id = Self.key(name, point)
        item = MKMapItem(placemark: MKPlacemark(coordinate: point))
        item.name = name
    }

    var formattedDistance: String {
        if distance < 1_000 {
            return "\(Int(distance.rounded()).formatted()) m"
        }
        return "\((distance / 1_000).formatted(.number.precision(.fractionLength(1)))) km"
    }

    func getDirections(by transportation: Transportation) {
        let mode = switch transportation {
        case .any: MKLaunchOptionsDirectionsModeDefault
        case .walk: MKLaunchOptionsDirectionsModeWalking
        case .drive: MKLaunchOptionsDirectionsModeDriving
        case .transit: MKLaunchOptionsDirectionsModeTransit
        }
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: mode])
    }
}
