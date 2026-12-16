import MapKit
import Testing
@testable import Plotwist

struct CategoryTests {
    @Test func civicSpacesAreNotNature() {
        #expect(!Activity.Kind.nature.accepts(name: "Herald Square", category: .park))
        #expect(!Activity.Kind.nature.accepts(name: "Verizon Plaza", category: .park))
        #expect(Activity.Kind.nature.accepts(name: "Madison Square Park", category: .park))
        #expect(!Activity.Kind.nature.accepts(name: "Park Café", category: .cafe))
    }

    @Test func poolRequiresEvidenceOfBilliards() {
        #expect(Activity.Kind.pool.accepts(name: "Space Billiard", category: nil))
        #expect(Activity.Kind.pool.accepts(name: "Snooker NYC", category: .nightlife))
        #expect(!Activity.Kind.pool.accepts(name: "Swimming Pool", category: nil))
        #expect(!Activity.Kind.pool.accepts(name: "Amateur Pool League", category: nil))
    }

    @MainActor @Test func tokyoWardsShareCityButNotOtherMunicipalities() {
        #expect(CityResolver.city(locality: "Shibuya-ku", region: "Tokyo", code: "JP").locality == "Tokyo")
        #expect(CityResolver.city(locality: "Hachioji", region: "Tokyo", code: "JP").locality == "Hachioji")
    }
}

@MainActor @Test func allDoorIllustrationsLoadAtTheSharedArtboardSize() throws {
    for activity in Activity.wheel {
        let image = try #require(activity.id.illustration)
        #expect(image.size == CGSize(width: 240, height: 372))
    }
}

@MainActor @Test func extraOutingsRequireMatchingPOIAndHaveFallbackArt() {
    let categories: [Activity.Kind: MKPointOfInterestCategory] = [
        .museum: .museum, .library: .library, .theater: .theater
    ]
    for (kind, category) in categories {
        #expect(Activity.Kind.outings.contains(kind))
        #expect(kind.accepts(name: "Venue", category: category))
        #expect(!kind.accepts(name: "Venue", category: .movieTheater))
        #expect(!kind.accepts(name: "Venue", category: nil))
        #expect(UIImage(systemName: kind.art) != nil)
    }
}
