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
        var host = false
        var isHost: Bool { host || id == SessionStore.hostID }
        #if DEBUG
        var debugCoordinate: CLLocationCoordinate2D?
        #endif
    }

    nonisolated static let spinLimit = 3
    nonisolated static let hostID = "you"
    #if DEBUG
    private static let mockFriends = [
        Participant(id: "maya", name: "Maya"),
        Participant(id: "eli", name: "Eli"),
        Participant(id: "noa", name: "Noa")
    ]
    #endif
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

    @ObservationIgnored private lazy var api = CrewAPI()
    @ObservationIgnored private var queue: Task<Void, Never>?
    @ObservationIgnored private var refreshQueued = false
    @ObservationIgnored private var members: [Member] = []
    @ObservationIgnored private var round: Round?
    private(set) var room: Crew?
    private(set) var saving = false
    private(set) var errorMessage: String?
    private(set) var reconnect = 0
    var myID: String { room == nil ? Self.hostID : api.userID }
    var isHost: Bool { room == nil || room?.host_id == myID }
    var me: Participant? { participants.first { $0.id == myID } }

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
    #if DEBUG
    var availableFriends: [Participant] {
        Self.mockFriends.filter { friend in !participants.contains { $0.id == friend.id } }
    }

    #endif

    var canSpin: Bool {
        isHost && !saving && phase == .ready &&
            remaining > 0 && participants.allSatisfy(\.ready)
    }

    func beginSpin(as participantID: String = hostID, direction: Double = 1) async {
        guard participantID == Self.hostID, canSpin else { return }
        if let room {
            let expected = round?.id
            perform {
                try await self.refresh(room)
                guard self.phase == .ready, self.round?.id == expected else { return }
                try await self.searchPlaces(direction: direction)
            }
        } else {
            try? await searchPlaces(direction: direction)
        }
    }

    private func searchPlaces(direction: Double) async throws {
        phase = .searching
        clearAvailability()
        let radius = PlacePicker.radius(minutes: travelTime.minutes, transportation: transportation)
        origin = nil
        let provider: any MemberLocationProvider
        if let room {
            provider = SharedLocations(members: members, host: room.host_id)
        } else {
            provider = locations
        }
        let resolved = SearchOrigin.resolve(await provider.locations(for: crew))
        if room != nil, resolved.reason == .demo {
            phase = .assembling
            throw CrewAPI.LocationError.unavailable
        }
        origin = resolved
        let results: [[Place]]
        do {
            let matches = try await search.search(around: resolved.coordinate, radius: radius)
            var excluded = history.excludedIDs()
            if let room { excluded.formUnion(try await api.recent(room)) }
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
        if let room {
            let active: Round
            if let round { active = round } else { active = try await api.newRound(room) }
            spinDirection = direction
            try await api.spin(crew: room, round: active, origin: resolved,
                               category: Activity.wheel[index].id.rawValue, places: results[index])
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
        guard isHost, phase == .revealed, remaining > 0 else { return }
        if let room, let round {
            perform {
                guard self.round?.current?.id == round.current?.id, self.phase == .revealed else { return }
                try await self.api.transition(.lobby, crew: room, round: round)
            }
            return
        }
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
        if room != nil {
            guard !saving, phase == .revealed, participantID == Self.hostID,
                  votes[myID] != vote, let pick = round?.current else { return false }
            perform {
                guard self.round?.current?.id == pick.id, self.phase == .revealed else { return }
                try await self.api.vote(vote, pick: pick)
            }
            return true
        }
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
        if let room {
            guard isHost, phase == .committed || phase == .ended else { return }
            perform {
                try await self.api.ready(false, crew: room)
                _ = try await self.api.newRound(room)
            }
            return
        }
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

    #if DEBUG
    func startGroup() {
        guard room == nil, !busy, participants.isEmpty else { return }
        participants = [Participant(id: Self.hostID, name: "You")]
        reset()
    }

    func addDemoFriend(_ id: String) {
        guard canManageRoster, !participants.isEmpty,
              let friend = availableFriends.first(where: { $0.id == id }) else { return }
        invite(friend)
    }

    func addDebugFriend(at point: CLLocationCoordinate2D, ready: Bool = false) {
        guard canManageRoster, !participants.isEmpty else { return }
        var number = 1
        while participants.contains(where: { $0.id == "guest-\(number)" }) { number += 1 }
        invite(Participant(id: "guest-\(number)", name: "Guest \(number)", ready: ready, debugCoordinate: point))
    }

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

    #endif

    func leaveGroup() {
        guard !busy else { return }
        if let room {
            perform {
                try await self.api.leave(room)
                self.detach()
            }
            return
        }
        participants = []
        reset()
    }

    func toggleReadiness(_ id: String) {
        guard canManageRoster,
              let index = participants.firstIndex(where: { $0.id == id }) else { return }
        if let room {
            guard id == myID else { return }
            let ready = !participants[index].ready
            perform { try await self.api.ready(ready, crew: room) }
            return
        }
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

extension SessionStore {
    func connect() {
        guard room == nil, participants.isEmpty, !busy,
              ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        perform {
            try await self.api.authenticate()
            if let id = UserDefaults.standard.string(forKey: "activeCrew") {
                self.room = try await self.api.restore(id)
                if self.room == nil { self.detach() }
            }
        }
    }

    func enter(name: String, value: String, joining: Bool) {
        guard room == nil, participants.isEmpty, !busy else { return }
        perform {
            try await self.api.authenticate()
            let created = try await self.api.enter(name: name, value: value, joining: joining)
            UserDefaults.standard.set(created.id, forKey: "activeCrew")
            UserDefaults.standard.set(name, forKey: "displayName")
            self.room = created
        }
    }

    func listen() async {
        guard let room else { return }
        do {
            try await api.listen(room) { [weak self] in self?.requestRefresh(room) }
        } catch {
            if !Task.isCancelled { errorMessage = "Live updates interrupted. Check your connection." }
        }
    }

    func retry() {
        errorMessage = nil
        if let room {
            reconnect += 1
            requestRefresh(room)
        } else {
            connect()
        }
    }

    private func detach() {
        UserDefaults.standard.removeObject(forKey: "activeCrew")
        room = nil
        round = nil
        members = []
        participants = []
        phase = .ready
        reset()
    }

    // Serialize realtime invalidations and user writes. Never apply a delayed
    // snapshot over a more recent local transition.
    private func enqueue(_ work: @escaping @MainActor () async throws -> Void) {
        let previous = queue
        queue = Task {
            await previous?.value
            do {
                try await work()
            } catch {
                if phase == .searching { phase = .ready }
                if error is CrewAPI.LocationError {
                    errorMessage = error.localizedDescription
                } else if error.localizedDescription.contains("invalid invite code") {
                    errorMessage = "Invalid invite code. Check the code and try again."
                } else {
                    errorMessage = "Couldn’t sync your crew. Check your connection and try again."
                }
            }
        }
    }

    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        guard !saving else { return }
        saving = true
        errorMessage = nil
        enqueue {
            defer { self.saving = false }
            try await action()
            if let room = self.room { try await self.refresh(room) }
        }
    }

    private func requestRefresh(_ crew: Crew) {
        guard !refreshQueued, room?.id == crew.id else { return }
        refreshQueued = true
        enqueue {
            self.refreshQueued = false
            guard self.room?.id == crew.id else { return }
            try await self.refresh(crew)
        }
    }

    private func refresh(_ crew: Crew) async throws {
        let roster = try await api.members(crew)
        guard roster.contains(where: { $0.user_id == api.userID }) else {
            detach()
            return
        }
        let latest = try await api.round(crew)
        members = roster
        participants = roster.map {
            Participant(id: $0.user_id, name: $0.profiles.display_name ?? "Player",
                        ready: $0.is_ready, host: $0.user_id == crew.host_id)
        }
        let previous = round
        round = latest
        remaining = latest?.spins_left ?? Self.spinLimit
        guard let latest, latest.status != "lobby", let pick = latest.current,
              let index = Activity.wheel.firstIndex(where: { $0.id.rawValue == pick.category }) else {
            votes = [:]
            place = nil
            selection = nil
            phase = participants.allSatisfy(\.ready) ? .ready : .assembling
            if previous?.id != latest?.id {
                origin = nil
                clearAvailability()
            }
            return
        }

        selection = index
        place = pick.place
        votes = [:]
        let ids = Set(participants.map(\.id))
        for ballot in latest.votes where ballot.pick_id == pick.id && ids.contains(ballot.user_id) {
            votes[ballot.user_id] = ballot.vote == "like" ? .like : .dislike
        }
        switch latest.status {
        case "locked", "completed": phase = .committed
        case "cancelled": phase = .ended
        default:
            let newSpin = previous?.id != latest.id || previous?.spins_left != remaining
            if newSpin { phase = .spinning }
            else if phase != .spinning { phase = .revealed }
            let decision = CrewDecision.resolve(host: isHost, members: voterCount, likes: likeCount,
                                                dislikes: voteCount - likeCount, alternative: latest.alternative != nil,
                                                remaining: remaining)
            guard decision != .wait else { return }
            if voteCount - likeCount > voterCount / 2 { history.dislike(pick.place.id) }
            try await api.transition(decision, crew: crew, round: latest)
            if decision == .approve { history.visit(pick.place.id) }
            try await refresh(crew)
        }
    }
}
