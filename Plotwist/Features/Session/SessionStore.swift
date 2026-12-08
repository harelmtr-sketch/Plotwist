import Observation

@Observable @MainActor
final class SessionStore {
    enum Phase: Equatable {
        case assembling, ready, spinning, revealed, committed, ended
    }

    enum Vote: Hashable {
        case like, dislike
    }

    struct Participant: Identifiable {
        let id: String
        let name: String
        var ready = false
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
    var travelTime = "Any"
    var budget = "Any"
    var transportation = "Any"
    var haptics = true
    var demoSelection: Int?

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

    func beginSpin(as participantID: String = hostID, direction: Double = 1) {
        guard participantID == Self.hostID, canSpin else { return }
        votes = [:]
        selection = demoSelection ?? Int.random(in: Activity.wheel.indices)
        spinDirection = direction
        remaining -= 1
        phase = .spinning
    }

    func finishSpin() {
        guard phase == .spinning else { return }
        phase = .revealed
    }

    @discardableResult
    func vote(_ vote: Vote, as participantID: String = hostID) -> Bool {
        guard phase == .revealed, votes[participantID] != vote else { return false }
        let isVoter = participants.isEmpty
            ? participantID == Self.hostID
            : participants.contains { $0.id == participantID }
        guard isVoter else { return false }
        votes[participantID] = vote
        guard voteCount == voterCount else { return true }
        if likeCount > voterCount / 2 {
            phase = .committed
        } else if remaining == 0 {
            phase = .ended
        } else {
            selection = nil
            phase = .ready
        }
        return true
    }

    func reset() {
        guard phase != .spinning else { return }
        pendingReadiness.values.forEach { $0.cancel() }
        pendingReadiness.removeAll()
        remaining = Self.spinLimit
        selection = nil
        votes = [:]
        for index in participants.indices {
            participants[index].ready = false
        }
        phase = participants.isEmpty ? .ready : .assembling
    }

    func startGroup() {
        guard phase != .spinning, participants.isEmpty else { return }
        participants = [Participant(id: Self.hostID, name: "You")]
        reset()
    }

    func addDemoFriend(_ id: String) {
        guard canManageRoster, !participants.isEmpty,
              let friend = availableFriends.first(where: { $0.id == id }) else { return }
        participants.append(friend)
        updateReadinessPhase()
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
        guard phase != .spinning else { return }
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
        phase = participants.allSatisfy(\.ready) ? .ready : .assembling
    }
}
