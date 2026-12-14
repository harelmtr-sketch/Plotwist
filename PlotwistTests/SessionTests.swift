import MapKit
import Testing
@testable import Plotwist

@MainActor
struct SessionTests {
    private let suite = UUID().uuidString
    private var defaults: UserDefaults { UserDefaults(suiteName: suite)! }
    private var history: PlaceHistory { PlaceHistory(defaults: defaults) }

    private struct MissingLocation: MemberLocationProvider {
        func locations(for participants: [SessionStore.Participant]) async -> [CrewMemberLocation] { [] }
    }

    private struct StubSearch: PlaceSearching {
        let count: Int

        func search(around center: CLLocationCoordinate2D, radius: Double) async throws -> [[Place]] {
            #expect(center.latitude == 32.3215)
            #expect(center.longitude == 34.8532)
            if count < 0 { throw URLError(.notConnectedToInternet) }
            var results = Array(repeating: [Place](), count: Activity.wheel.count)
            results[4] = (0..<count).map { testPlace($0 + 1) }
            return results
        }
    }

    private func session(count: Int = 2) -> SessionStore {
        SessionStore(locations: MissingLocation(), search: StubSearch(count: count), history: history)
    }

    #if DEBUG
    @Test func debugCrewKeepsTheDeviceHostAndUsesTheRequestedSize() throws {
        let store = session()
        store.seedDebugCrew("unknown:4")
        #expect(store.participants.isEmpty)
        store.seedDebugCrew("tokyo:4")
        #expect(store.readyCount == 4 && store.canSpin)
        #expect(store.participants[0].id == SessionStore.hostID)
        #expect(store.participants[0].debugCoordinate == nil)
        for member in store.participants.dropFirst() {
            let point = try #require(member.debugCoordinate)
            #expect(point.latitude == 35.6812 && point.longitude == 139.7671)
        }
        store.removeDemoFriend("guest-2")
        #expect(store.readyCount == 3)
        store.toggleReadiness("guest-1")
        #expect(!store.canSpin)
    }

    @Test func jitterStaysWithinThreeKilometers() {
        for city in DebugCity.presets {
            let center = CLLocation(latitude: city.coordinate.latitude, longitude: city.coordinate.longitude)
            let point = DebugCity.jitter(city.coordinate)
            #expect(CLLocationCoordinate2DIsValid(point))
            // Allow for the spherical offset and Core Location's ellipsoidal distance.
            #expect(center.distance(from: CLLocation(latitude: point.latitude, longitude: point.longitude)) < 3_020)
        }
    }
    #endif

    @Test func visitExpiresAfterThirtyDaysButDislikePersists() {
        defer { defaults.removePersistentDomain(forName: suite) }
        let now = Date()
        let expires = now.addingTimeInterval(30 * 86_400)
        history.visit("visited", at: now)
        history.dislike("disliked")
        #expect(history.excludedIDs(at: expires.addingTimeInterval(-1)) == ["visited", "disliked"])
        #expect(history.excludedIDs(at: expires) == ["disliked"])
    }

    @Test func emptyOrFailedSearchNeverSpendsASpin() async {
        for count in [0, -1] {
            let store = session(count: count)
            await store.beginSpin()
            #expect(store.usingDemoLocation)
            #expect(store.searchMessage != nil)
            #expect(store.canSpin && store.remaining == 3)
            #expect(store.selection == nil)
        }
    }

    @Test func majorityDislikeReplacesThePlaceAndLockPersistsAcrossSessions() async throws {
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = session()
        store.startGroup()
        store.addDemoFriend("maya")
        store.addDemoFriend("eli")
        await store.beginSpin()
        #expect(store.phase == .assembling && store.remaining == 3)
        store.toggleReadiness("you")
        store.toggleReadiness("maya")
        #expect(!store.canSpin)
        store.toggleReadiness("eli")
        await store.beginSpin(as: "maya")
        #expect(store.phase == .ready && store.remaining == 3)
        await store.beginSpin(direction: -1)
        store.toggleReadiness("eli")
        #expect(store.spinDirection == -1 && store.participants.allSatisfy(\.ready))
        store.finishSpin()
        let first = try #require(store.place?.id)
        #expect(!store.vote(.like, as: "stranger"))
        store.vote(.dislike)
        #expect(store.place?.id == first && history.excludedIDs().isEmpty)
        store.vote(.dislike, as: "maya")
        let second = try #require(store.place?.id)
        #expect(first != second && store.selection == 4)
        #expect(store.phase == .revealed && store.remaining == 2 && store.votes.isEmpty)
        #expect(history.excludedIDs() == [first])
        store.vote(.like)
        store.vote(.like, as: "maya")
        #expect(store.phase == .revealed && store.voteCount == 2)
        store.vote(.dislike, as: "maya")
        store.vote(.like, as: "eli")
        #expect(store.phase == .committed && store.likeCount == 2)
        #expect(!store.vote(.dislike))
        #expect(history.excludedIDs() == [first, second])
        let fresh = session()
        await fresh.beginSpin()
        #expect(fresh.canSpin && fresh.unavailable.count == 8)
    }

    @Test func threeSpinsAndAlternativesOnFinalSpin() async {
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = session()
        for remaining in [2, 1, 0] {
            await store.beginSpin()
            await store.beginSpin()
            #expect(store.selection == 4 && store.phase == .spinning)
            #expect(store.remaining == remaining)
            store.finishSpin()
            store.returnToWheel()
        }
        #expect(!store.canSpin && store.phase == .revealed)
        store.vote(.dislike)
        #expect(store.remaining == 0 && store.phase == .revealed)
        store.vote(.dislike)
        #expect(store.phase == .ended && !store.canSpin)
        store.reset()
        #expect(store.remaining == 3 && store.selection == nil)
    }

    @Test func tieDoesNotBlacklistAndExhaustionReturnsToWheel() async {
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = session(count: 1)
        store.startGroup()
        store.addDemoFriend("maya")
        store.toggleReadiness("you")
        store.toggleReadiness("maya")
        await store.beginSpin()
        store.finishSpin()
        store.vote(.like)
        store.vote(.dislike, as: "maya")
        #expect(store.canSpin && store.remaining == 2 && history.excludedIDs().isEmpty)
        store.leaveGroup()
        #expect(store.participants.isEmpty && store.canSpin && store.remaining == 3)
        await store.beginSpin()
        store.finishSpin()
        store.vote(.dislike)
        #expect(store.canSpin && store.remaining == 2 && store.selection == nil)
    }

    @Test func automaticReadinessRespectsRemovalAndManualChanges() async throws {
        let store = session()
        store.startGroup()
        for id in ["maya", "eli", "noa"] { store.addDemoFriend(id) }
        #expect(store.readyCount == 0 && !store.canSpin)
        store.removeDemoFriend("eli")
        store.toggleReadiness("noa")
        store.toggleReadiness("noa")
        try await Task.sleep(for: .milliseconds(2300))
        #expect(store.participants.first(where: { $0.id == "maya" })?.ready == true)
        #expect(store.participants.first(where: { $0.id == "noa" })?.ready == false)
        #expect(!store.participants.contains { $0.id == "eli" })
        #expect(store.readyCount == 1 && !store.canSpin)
        store.toggleReadiness("noa")
        store.toggleReadiness(SessionStore.hostID)
        #expect(store.canSpin)
    }
}
