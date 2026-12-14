import MapKit
import Testing
@testable import Plotwist

struct PlacePickerTests {
    @Test func radiusUsesSelectedSpeedAndFloor() {
        #expect(PlacePicker.radius(minutes: 15, transportation: .walk) == 1_250)
        #expect(PlacePicker.radius(minutes: 15, transportation: .transit) == 3_750)
        #expect(PlacePicker.radius(minutes: 15, transportation: .drive) == 7_500)
        #expect(PlacePicker.radius(minutes: TravelTime.any.minutes, transportation: .any) == 15_000)
        #expect(PlacePicker.radius(minutes: 1, transportation: .walk) == 500)
    }

    @Test func centroidUsesOnlyReadyMembersWhoShared() throws {
        let members = [
            member(10, 10, host: true), member(14, 16), member(60, 20, ready: false),
            CrewMemberLocation(isHost: false, ready: true, sharedCoordinate: nil, city: nil)
        ]
        let center = try #require(PlacePicker.centroid(of: members))
        #expect(center.latitude == 12)
        #expect(center.longitude == 13)
        #expect(PlacePicker.centroid(of: Array(members.suffix(2))) == nil)
    }

    @Test func unresolvedGuestsUseHostLocation() {
        let host = member(32, 34, host: true)
        let guest = CrewMemberLocation(isHost: false, ready: true, sharedCoordinate: nil, city: nil)
        let result = SearchOrigin.resolve([guest, host, guest])
        #expect(result.reason == .guestLocationsUnavailable)
        #expect(result.coordinate.latitude == 32)
        #expect(result.coordinate.longitude == 34)
        #expect(SearchOrigin.resolve([host]).reason == .solo)
    }

    @Test func sameCityUsesReadyMidpoint() {
        let result = SearchOrigin.resolve([
            member(32, 34, host: true), member(32.02, 34.04), member(1, 2, city: "Other", ready: false),
            CrewMemberLocation(isHost: false, ready: true, sharedCoordinate: nil, city: nil)
        ])
        #expect(result.reason == .midpoint(count: 2, city: "City"))
        #expect(abs(result.coordinate.latitude - 32.01) < 0.00001)
        #expect(abs(result.coordinate.longitude - 34.02) < 0.00001)
    }

    @Test func fallbackUsesHostAndChecksEveryMember() {
        let host = member(32, 34, host: true)
        let unknown = CrewMemberLocation(isHost: false, ready: true, sharedCoordinate: host.sharedCoordinate, city: nil)
        for guest in [member(32.01, 34, city: "Other"), member(32, 34, country: "US")] {
            let result = SearchOrigin.resolve([guest, host])
            #expect(result.reason == .differentCities)
            #expect(result.coordinate.latitude == 32)
        }
        #expect(SearchOrigin.resolve([host, unknown]).reason == .unconfirmedCity)
        let spread = SearchOrigin.resolve([host, member(32, 34), member(32.6, 34)])
        #expect(spread.reason == .tooSpreadOut)
        #expect(spread.coordinate.latitude == 32)
        #expect(SearchOrigin.resolve([]).reason == .demo)
    }

    private func member(_ lat: Double, _ lon: Double, host: Bool = false, city: String = "City",
                        country: String = "IL", ready: Bool = true) -> CrewMemberLocation {
        CrewMemberLocation(isHost: host, ready: ready, sharedCoordinate: .init(latitude: lat, longitude: lon),
                           city: CityKey(locality: city, countryCode: country))
    }

    @MainActor @Test func exclusionsDistanceOrderDuplicatesAndTopFive() {
        let places = (1...9).map { testPlace($0) }
        let eligible = PlacePicker.eligible(places.reversed() + [places[2]], radius: 900, excluding: [places[1].id])
        #expect(eligible.map(\.name) == ["1", "3", "4", "5", "6", "7", "8"])
        var random = SeededRandom()
        let draws = (0..<100).compactMap { _ in PlacePicker.candidate(from: eligible, using: &random)?.id }
        #expect(Set(draws) == Set(eligible.prefix(5).map(\.id)))
        #expect(PlacePicker.candidate(from: [], using: &random) == nil)
        #expect(testPlace(1).id == places[0].id)
        #expect(places[0].formattedDistance.hasSuffix(" m"))
        #expect(testPlace(12).formattedDistance.hasSuffix(" km"))
    }

    @MainActor @Test func fairCategoryDrawIgnoresResultCountsAndEmptySlices() {
        let results = [[], [testPlace(1)], [], (1...20).map { testPlace($0) }]
        var random = SeededRandom()
        let draws = (0..<10_000).compactMap { _ in PlacePicker.category(in: results, using: &random) }
        #expect(Set(draws) == [1, 3])
        #expect((4800...5200).contains(draws.filter { $0 == 1 }.count))
        #expect(PlacePicker.category(in: [[], []], using: &random) == nil)
    }

    private struct SeededRandom: RandomNumberGenerator {
        var state: UInt64 = 17
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1
            return state
        }
    }
}

@MainActor
func testPlace(_ index: Int) -> Place {
    let item = MKMapItem(placemark: MKPlacemark(coordinate: .init(latitude: Double(index) / 1_000, longitude: 0)))
    item.name = String(index)
    return Place(item: item, origin: CLLocation(latitude: 0, longitude: 0))!
}
