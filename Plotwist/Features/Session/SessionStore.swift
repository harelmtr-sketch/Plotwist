import Observation

@Observable @MainActor
final class SessionStore {
    enum Phase: Equatable {
        case assembling, ready, spinning, revealed, committed
    }

    struct Participant: Identifiable {
        let id: String
        let name: String
        let symbol: String
        var ready = false
    }

    static let spinLimit = 3
    private(set) var phase = Phase.ready
    private(set) var remaining = SessionStore.spinLimit
    private(set) var selection: Int?
    private(set) var spinDirection = 1.0
    private(set) var participants: [Participant] = []
    var travelTime = "Any"
    var budget = "Any"
    var transportation = "Any"
    var haptics = true
    var demoSelection: Int?

    var canSpin: Bool {
        (phase == .ready || phase == .revealed) &&
            remaining > 0 && participants.allSatisfy(\.ready)
    }

    func beginSpin(direction: Double = 1) {
        guard canSpin else { return }
        selection = demoSelection ?? Int.random(in: Activity.wheel.indices)
        spinDirection = direction
        remaining -= 1
        phase = .spinning
    }

    func finishSpin() {
        guard phase == .spinning else { return }
        phase = .revealed
    }

    func accept() {
        guard phase == .revealed else { return }
        phase = .committed
    }

    func reset() {
        guard phase != .spinning else { return }
        remaining = Self.spinLimit
        selection = nil
        for index in participants.indices {
            participants[index].ready = false
        }
        phase = participants.isEmpty ? .ready : .assembling
    }

    func startGroup() {
        guard phase != .spinning, participants.isEmpty else { return }
        participants = [Participant(id: "you", name: "You", symbol: "person.crop.circle.fill")]
        reset()
    }

    func addDemoFriends() {
        guard phase != .spinning, participants.count == 1 else { return }
        participants.append(contentsOf: [
            Participant(id: "maya", name: "Maya", symbol: "person.crop.circle.fill"),
            Participant(id: "eli", name: "Eli", symbol: "person.crop.circle.fill")
        ])
        updateReadinessPhase()
    }

    func leaveGroup() {
        guard phase != .spinning else { return }
        participants = []
        reset()
    }

    func toggleReadiness(_ id: String) {
        guard phase != .spinning,
              let index = participants.firstIndex(where: { $0.id == id }) else { return }
        participants[index].ready.toggle()
        updateReadinessPhase()
    }

    private func updateReadinessPhase() {
        guard phase == .ready || phase == .assembling else { return }
        phase = participants.allSatisfy(\.ready) ? .ready : .assembling
    }
}
