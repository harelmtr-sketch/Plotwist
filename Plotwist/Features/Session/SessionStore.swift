import CoreLocation
import Observation

@Observable @MainActor
final class SessionStore {
    enum Phase: Equatable {
        case assembling, ready, searching, spinning, revealed, committed, ended
    }

    enum Vote: Hashable {
        case like, dislike
    }

    struct Participant: Identifiable {
        let id: String
        let name: String
        var ready = false
        #if DEBUG
        var debugCoordinate: CLLocationCoordinate2D?
        #endif
    }

    static let spinLimit = 3
    static let hostID = "you"
    private static let mockFriends = [
        Participant(id: "maya", name: "Maya"),
        Participant(id: "eli", name: "Eli"),
        Participant(id: "noa", name: "Noa")
    ]
    private(set) var phase = Phase.ready
    private(set) var remaining = SessionStore.spinLimit
    private(set) var selection: Int?
    private(set) var spinDirection = 1.0
    private(set) var participants: [Participant] = []
    private(set) var votes: [String: Vote] = [:]
    @ObservationIgnored private var pendingReadiness: [String: Task<Void, Never>] = [:]
    private let locations: any MemberLocationProvider
    private let search: any PlaceSearching
    private let history: PlaceHistory
    private var candidates: [Place] = []
    private(set) var place: Place?
    private(set) var unavailable: Set<Int> = []
    private(set) var origin: SearchOrigin?
    var usingDemoLocation: Bool { origin?.reason == .demo }
    private(set) var searchMessage: String?

    var travelTime = TravelTime.any { didSet { clearAvailability() } }
    var budget = Budget.any
    var transportation = Transportation.any { didSet { clearAvailability() } }
    var haptics = true

    init(locations: any MemberLocationProvider = DemoMemberLocationProvider(),
         search: any PlaceSearching = PlaceSearch(), history: PlaceHistory = PlaceHistory()) {
        self.locations = locations
        self.search = search
        self.history = history
    }

    var busy: Bool { phase == .searching || phase == .spinning }
    var crew: [Participant] {
        participants.isEmpty ? [Participant(id: Self.hostID, name: "You", ready: true)] : participants
    }

    var readyCount: Int { participants.filter(\.ready).count }
    var voteCount: Int { votes.count }
    var likeCount: Int { votes.values.filter { $0 == .like }.count }
    var voterCount: Int { max(1, participants.count) }
    var canManageRoster: Bool { phase == .ready || phase == .assembling }
    var availableFriends: [Participant] {
        Self.mockFriends.filter { friend in !participants.contains { $0.id == friend.id } }
    }

    var canSpin: Bool {
        phase == .ready &&
            remaining > 0 && participants.allSatisfy(\.ready)
    }

    func beginSpin(as participantID: String = hostID, direction: Double = 1) async {
        guard participantID == Self.hostID, canSpin else { return }
        phase = .searching
        clearAvailability()
        let radius = PlacePicker.radius(minutes: travelTime.minutes, transportation: transportation)
        origin = nil
        let resolved = SearchOrigin.resolve(await locations.locations(for: crew))
        origin = resolved
        let results: [[Place]]
        do {
            let matches = try await search.search(around: resolved.coordinate, radius: radius)
            let excluded = history.excludedIDs()
            results = matches.map { PlacePicker.eligible($0, radius: radius, excluding: excluded) }
        } catch {
            searchMessage = "Couldn’t look up places. Check your connection and try again."
            phase = .ready
            return
        }

        unavailable = Set(results.indices.filter { results[$0].isEmpty })
        var random = SystemRandomNumberGenerator()
        guard let index = PlacePicker.category(in: results, using: &random) else {
            searchMessage = "No new places nearby. Try a longer travel time or another way to get there."
            phase = .ready
            return
        }
        selection = index
        candidates = results[index]
        place = PlacePicker.candidate(from: candidates, using: &random)
        votes = [:]
        spinDirection = direction
        remaining -= 1
        phase = .spinning
    }

    private func clearAvailability() {
        unavailable = []
        searchMessage = nil
    }

    func returnToWheel() {
        guard phase == .revealed, remaining > 0 else { return }
        selection = nil
        place = nil
        candidates = []
        votes = [:]
        phase = .ready
    }

    func finishSpin() {
        guard phase == .spinning else { return }
        phase = .revealed
    }

    @discardableResult
    func vote(_ vote: Vote, as participantID: String = hostID) -> Bool {
        guard phase == .revealed, let place, let selection,
              votes[participantID] != vote, crew.contains(where: { $0.id == participantID }) else { return false }
        votes[participantID] = vote
        if voteCount - likeCount > voterCount / 2 {
            history.dislike(place.id)
            candidates.removeAll { $0.id == place.id }
            var random = SystemRandomNumberGenerator()
            if let next = PlacePicker.candidate(from: candidates, using: &random) {
                self.place = next
                votes = [:]
                return true
            }
            unavailable.insert(selection)
            if remaining > 0 {
                searchMessage = "No more places for this activity. Spin again to try another."
            }
        } else if voteCount < voterCount {
            return true
        } else if likeCount > voterCount / 2 {
            history.visit(place.id)
            phase = .committed
            return true
        }

        // A tie or an exhausted category returns the crew to the wheel.
        if remaining == 0 {
            phase = .ended
        } else {
            returnToWheel()
        }
        return true
    }

    func reset() {
        guard !busy else { return }
        pendingReadiness.values.forEach { $0.cancel() }
        pendingReadiness.removeAll()
        clearAvailability()
        origin = nil
        candidates = []
        place = nil
        remaining = Self.spinLimit
        selection = nil
        votes = [:]
        for index in participants.indices {
            participants[index].ready = false
        }
        phase = participants.isEmpty ? .ready : .assembling
    }

    func startGroup() {
        guard !busy, participants.isEmpty else { return }
        participants = [Participant(id: Self.hostID, name: "You")]
        reset()
    }

    func addDemoFriend(_ id: String) {
        guard canManageRoster, !participants.isEmpty,
              let friend = availableFriends.first(where: { $0.id == id }) else { return }
        invite(friend)
    }

    #if DEBUG
    func addDebugFriend(at point: CLLocationCoordinate2D, ready: Bool = false) {
        guard canManageRoster, !participants.isEmpty else { return }
        var number = 1
        while participants.contains(where: { $0.id == "guest-\(number)" }) { number += 1 }
        invite(Participant(id: "guest-\(number)", name: "Guest \(number)", ready: ready, debugCoordinate: point))
    }
    #endif

    private func invite(_ friend: Participant) {
        let id = friend.id
        participants.append(friend)
        updateReadinessPhase()
        guard !friend.ready else { return }
        pendingReadiness[id] = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(2))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            self?.pendingReadiness[id] = nil
            self?.toggleReadiness(id)
        }
    }

    func removeDemoFriend(_ id: String) {
        guard canManageRoster, id != Self.hostID else { return }
        pendingReadiness.removeValue(forKey: id)?.cancel()
        participants.removeAll { $0.id == id }
        updateReadinessPhase()
    }

    func leaveGroup() {
        guard !busy else { return }
        participants = []
        reset()
    }

    func toggleReadiness(_ id: String) {
        guard canManageRoster,
              let index = participants.firstIndex(where: { $0.id == id }) else { return }
        pendingReadiness.removeValue(forKey: id)?.cancel()
        participants[index].ready.toggle()
        updateReadinessPhase()
    }

    private func updateReadinessPhase() {
        guard phase == .ready || phase == .assembling else { return }
        clearAvailability()
        origin = nil
        phase = participants.allSatisfy(\.ready) ? .ready : .assembling
    }
}
