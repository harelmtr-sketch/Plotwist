import MapKit
import Testing
@testable import Plotwist

@MainActor @Test(.disabled("Run manually with a network connection for Midtown provider checks")) func providerProbe() async throws {
    let center = CLLocationCoordinate2D(latitude: 40.7502, longitude: -73.9877)
    let request = MKLocalSearch.Request()
    request.region = MKCoordinateRegion(center: center, latitudinalMeters: 5000, longitudinalMeters: 5000)
    request.naturalLanguageQuery = "Park"
    request.pointOfInterestFilter = .init(including: [.park, .nationalPark])
    let items = try await MKLocalSearch(request: request).start().mapItems
    print("CLASSIFICATION", items.filter { $0.name == "Herald Square" }.map { $0.pointOfInterestCategory?.rawValue ?? "-" })
    let results = try await PlaceSearch().search(around: center, radius: 2500)
    for (i, places) in results.enumerated() {
        print("PROBE", Activity.wheel[i].name, places.map(\.name))
    }
    #expect(!results[2].contains { $0.name == "Herald Square" })
}
