import MapKit

extension Activity.Kind: Codable {}
extension Transportation: Codable {}

struct Destination: Codable, Equatable {
    let category: Activity.Kind
    let name: String
    let address: String
    let latitude: Double
    let longitude: Double

    var point: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }

    @MainActor var place: Place { Place(name: name, point: point, distance: 0) }
}

struct Candidate: Codable {
    let destination: Destination
    let distance: Double
    let timeZone: String
}

struct Quest: Codable, Identifiable, Equatable {
    var id = UUID()
    let text: String
    var completed = false

    // The server requires the original challenge text when saving an existing quest.
    var displayText: String {
        guard let separator = text.range(of: " • ") else { return text }
        return String(text[separator.upperBound...])
    }
}

struct Souvenir: Codable, Identifiable {
    var id: UUID { quest.id }
    let quest: Quest
    let venue: String?
    var category: Activity.Kind? = nil
    let date: Date
}

struct Reply: Codable, Identifiable {
    enum Answer: String, Codable, CaseIterable {
        case coming = "in", declined = "not_feeling_it", unavailable

        var label: String {
            switch self {
            case .coming: "Coming"
            case .declined: "Not feeling it"
            case .unavailable: "Unavailable"
            }
        }
    }
    let id: String
    let name: String
    let answer: Answer
}

struct Outing: Codable, Identifiable {
    enum Status: String, Codable {
        case draft, proposed, confirmed, completed, cancelled
        var terminal: Bool { self == .completed || self == .cancelled }
    }
    enum Action {
        case resize(Int)
        case publish, confirm, complete(questDone: Bool), cancel
        case reschedule(Date?), replace(Candidate), quest(Quest?)
    }
    var id = UUID()
    var status = Status.draft
    var version = 0
    var revision = 0
    var destination: Destination
    var timeZone: String
    var meetingAt: Date?
    var completedAt: Date?
    var quest: Quest?
    var replies: [Reply] = []
    var previousCount = 0
    var partySize: Int?

    var partyLabel: String? {
        partySize.map { $0 == 1 ? "1 person" : "\($0) people" }
    }

    var zone: TimeZone { TimeZone(identifier: timeZone) ?? .current }

    func applying(_ action: Action) -> Self? {
        guard !status.terminal else { return nil }
        var next = self
        switch action {
        case .resize(let size):
            guard size > 0 else { return nil }
            next.partySize = size
        case .publish:
            guard status == .draft else { return nil }
            next.status = .proposed
            next.revision = 1
        case .confirm:
            guard status == .proposed else { return nil }
            next.status = .confirmed
        case .complete(let done):
            guard status == .confirmed else { return nil }
            next.status = .completed
            if done { next.quest?.completed = true }
        case .cancel:
            next.status = .cancelled
        case .quest(let quest):
            if let quest, quest.id != self.quest?.id {
                guard status == .confirmed, self.quest?.completed != false, !quest.completed else { return nil }
            }
            next.quest = quest
        case .reschedule(let time):
            next.meetingAt = time
        case .replace(let candidate):
            next.destination = candidate.destination
            next.timeZone = candidate.timeZone
            next.quest = nil
        }
        if status != .draft
            && (destination != next.destination || meetingAt != next.meetingAt || timeZone != next.timeZone)
        {
            next.revision += 1
            next.status = .proposed
            next.replies = []
        }
        return next
    }
}

struct VoteRoster {
    enum Seat {
        case host(Reply.Answer)
        case guest(Reply)
        case open(Int)
    }
    let seats: [Seat]

    init(plan: Outing, headcount: Int) {
        let open = max(0, (plan.partySize ?? headcount) - 1 - plan.replies.count)
        seats = [.host(.coming)] + plan.replies.map(Seat.guest) + (0..<open).map(Seat.open)
    }

    var total: Int { seats.count }

    var coming: Int {
        seats.count {
            switch $0 {
            case .host(let answer): answer == .coming
            case .guest(let reply): reply.answer == .coming
            case .open: false
            }
        }
    }
}

struct Area: Codable, Hashable {
    let name: String
    let latitude: Double
    let longitude: Double
    var point: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
}

struct Filters: Codable {
    var area: Area?
    var minutes = 30
    var transport = Transportation.drive
    var excluded: Set<Activity.Kind> = []
    var preferFree = false
    private(set) var budgetPreference: Budget? = nil
    var budget: Budget {
        get { budgetPreference ?? (preferFree ? .free : .any) }
        set { budgetPreference = newValue; preferFree = newValue == .free }
    }
    var haptics = true
    var partySize: Int?
    var headcount: Int { partySize ?? 2 }
    var radius: Double { PlacePicker.radius(minutes: minutes, transportation: transport) }

    @MainActor func pick(_ results: [[Place]], excluding ids: Set<String>) -> Candidate? {
        let eligible = results.enumerated().map { index, places -> [Place] in
            let kind = Activity.Kind.outings[index]
            guard !excluded.contains(kind) else { return [] }
            return PlacePicker.eligible(places, radius: radius, excluding: ids)
        }
        var rng = SystemRandomNumberGenerator()
        let preferred = eligible.indices.filter {
            !eligible[$0].isEmpty && Activity.Kind.outings[$0].budgetHint == budget
        }
        guard let index = preferred.randomElement() ?? PlacePicker.category(in: eligible, using: &rng),
            let place = PlacePicker.candidate(from: eligible[index], using: &rng)
        else { return nil }
        let destination = Destination(
            category: Activity.Kind.outings[index], name: place.name, address: place.address,
            latitude: place.coordinate.latitude, longitude: place.coordinate.longitude)
        return Candidate(
            destination: destination, distance: place.distance, timeZone: (place.timeZone ?? .current).identifier)
    }
}
