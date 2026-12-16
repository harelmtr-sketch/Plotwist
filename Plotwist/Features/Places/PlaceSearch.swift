import MapKit

@MainActor
protocol PlaceSearching {
    func search(around center: CLLocationCoordinate2D, radius: Double) async throws -> [[Place]]
}

struct PlaceSearch: PlaceSearching {
    var kinds = Activity.wheel.map(\.id)
    var excluded: Set<Activity.Kind> = []

    func search(around center: CLLocationCoordinate2D, radius: Double) async throws -> [[Place]] {
        let region = MKCoordinateRegion(center: center, latitudinalMeters: radius * 2, longitudinalMeters: radius * 2)
        let origin = CLLocation(latitude: center.latitude, longitude: center.longitude)
        return try await withThrowingTaskGroup(of: (Int, [Place]?).self) { group in
            for (index, activity) in kinds.enumerated() where !excluded.contains(activity) {
                group.addTask {
                    let places = await search(activity: activity, region: region, origin: origin)
                    return (index, places)
                }
            }

            var results = Array(repeating: [Place](), count: kinds.count)
            var failed = false
            for try await (index, places) in group {
                if let places { results[index] = places }
                else { failed = true }
            }
            if failed && results.allSatisfy(\.isEmpty) { throw URLError(.cannotLoadFromNetwork) }
            return results
        }
    }

    private func search(activity: Activity.Kind, region: MKCoordinateRegion, origin: CLLocation) async -> [Place]? {
        let spec = activity.search
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = spec.query
        request.resultTypes = .pointOfInterest
        request.region = region
        if #available(iOS 18, *) { request.regionPriority = .required }
        if !spec.categories.isEmpty {
            request.pointOfInterestFilter = MKPointOfInterestFilter(including: spec.categories)
        }
        do {
            let response = try await MKLocalSearch(request: request).start()
            return response.mapItems.compactMap { item in
                guard activity.accepts(name: item.name ?? "", category: item.pointOfInterestCategory) else { return nil }
                return Place(item: item, origin: origin)
            }
        } catch MKError.placemarkNotFound {
            return []
        } catch {
            return nil
        }
    }
}
