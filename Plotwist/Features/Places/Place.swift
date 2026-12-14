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
        let point = item.location.coordinate
        guard CLLocationCoordinate2DIsValid(point) else { return nil }
        let latitude = Int((point.latitude * 10_000).rounded())
        let longitude = Int((point.longitude * 10_000).rounded())
        id = item.identifier?.rawValue ?? "\(name.lowercased())|\(latitude)|\(longitude)"
        self.name = name
        self.item = item
        distance = origin.distance(from: item.location)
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
