import MapKit
import Observation

struct Journal: Codable {
    var filters = Filters()
    var candidate: Candidate?
    var shown: Set<String> = []
    var plan: Outing?
    var history: [Outing] = []
    var standalone: Quest?
    var keys: [Souvenir] = []

    var active: Quest? {
        if let quest = plan?.quest, !quest.completed { return quest }
        return standalone
    }

    mutating func receive(_ updated: Outing) {
        if let quest = updated.quest, quest.completed, !keys.contains(where: { $0.id == quest.id }) {
            keys.insert(
                Souvenir(quest: quest, venue: updated.destination.name, date: updated.completedAt ?? .now), at: 0)
        }
        if updated.status.terminal {
            if updated.status == .completed, !history.contains(where: { $0.id == updated.id }) {
                var memory = updated
                memory.replies = []
                history.insert(memory, at: 0)
            }
            plan = nil
            candidate = nil
            shown = []
        } else {
            plan = updated
        }
    }
}

@MainActor @Observable
final class HostStore {
    enum Phase { case idle, finding, opening, popping }
    enum Tab: String, CaseIterable { case history = "History", reveal = "Reveal", quests = "Quests" }

    private let defaults: UserDefaults
    private let key = InvitationService.local ? "local.journal.v1" : "journal.v1"
    private let service: any OutingService
    private let places: (any PlaceSearching)?
    private var recentSearch: (key: SearchKey, time: Date, results: [[Place]])?

    private struct SearchKey: Equatable {
        let latitude: Double
        let longitude: Double
        let radius: Double
        let excluded: Set<Activity.Kind>
    }
    private var searchTask: Task<Void, Never>?
    private var generation = UUID()
    private var reading = false
    var journal: Journal {
        didSet {
            do { defaults.set(try JSONEncoder().encode(journal), forKey: key) } catch {
                self.error = "Couldn’t save your changes on this device."
            }
        }
    }
    var tab = Tab.reveal
    var phase = Phase.idle
    var saving = false
    var offline = false
    var link: URL?
    var error: String?
    var needsLocation = false
    var questSheet = false
    var offerQuest = false
    var preferences = false
    var quickPanel = false
    var sharing = false
    var completedNotice = false

    init(
        defaults: UserDefaults = .standard, service: any OutingService = InvitationService(),
        places: (any PlaceSearching)? = nil
    ) {
        self.defaults = defaults
        self.service = service
        self.places = places
        journal = defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Journal.self, from: $0) } ?? Journal()
        offline = journal.plan?.version ?? 0 > 0
    }

    func stopSearch() {
        generation = UUID()
        searchTask?.cancel()
        phase = .idle
    }

    func search(reducedMotion: Bool) {
        guard phase == .idle, !saving else { return }
        let requestID = UUID()
        generation = requestID
        let filters = journal.filters
        needsLocation = false
        completedNotice = false
        offerQuest = false
        phase = .finding
        error = nil
        searchTask = Task {
            defer { if generation == requestID { phase = .idle } }
            do {
                let location = HostLocation()
                let point: CLLocationCoordinate2D
                if let area = filters.area {
                    point = area.point
                } else if let current = await location.coordinate() {
                    point = current
                } else {
                    throw HostFailure.location
                }
                try Task.checkCancellation()
                let candidate = try await nextCandidate(around: point, filters: filters)
                guard generation == requestID else { return }
                journal.shown.insert(candidate.destination.place.id)
                journal.candidate = candidate
                if !reducedMotion {
                    phase = .opening
                    try await Task.sleep(for: .milliseconds(760))
                    phase = .popping
                    try await Task.sleep(for: .milliseconds(440))
                }
                offerQuest = journal.plan == nil && journal.active == nil
            } catch {
                guard generation == requestID else { return }
                needsLocation = (error as? HostFailure) == .location
                self.error =
                    (error as? HostFailure)?.errorDescription
                    ?? "Couldn’t find a place. Check your connection and retry."
            }
        }
    }

    private func nextCandidate(around point: CLLocationCoordinate2D, filters: Filters) async throws -> Candidate {
        let key = SearchKey(latitude: point.latitude, longitude: point.longitude,
                            radius: filters.radius, excluded: filters.excluded)
        let excluded = PlaceHistory(defaults: defaults).excludedIDs().union(journal.shown)
        if let recentSearch, recentSearch.key == key, Date.now.timeIntervalSince(recentSearch.time) < 60,
           let next = filters.pick(recentSearch.results, excluding: excluded) {
            return next
        }
        let provider = places ?? PlaceSearch(kinds: Activity.Kind.outings, excluded: filters.excluded)
        let results = try await provider.search(around: point, radius: filters.radius)
        try Task.checkCancellation()
        guard let next = filters.pick(results, excluding: excluded) else { throw HostFailure.exhausted }
        recentSearch = (key, .now, results)
        return next
    }

    func dismissCandidate() {
        guard !saving, phase == .idle else { return }
        offerQuest = false
        journal.candidate = nil
        error = nil
        needsLocation = false
    }

    func savePreferences(_ filters: Filters) async -> Bool {
        if let plan = journal.plan, plan.partySize != filters.headcount {
            guard await apply(.resize(filters.headcount)) else { return false }
        }
        journal.filters = filters
        error = nil
        needsLocation = false
        return true
    }

    func accept(quest: Quest? = nil) async {
        guard let candidate = journal.candidate, !saving else { return }
        if quest != nil && (journal.active != nil || journal.plan != nil) { return }
        offerQuest = false
        if journal.plan != nil {
            guard await apply(.replace(candidate)) else { return }
        } else {
            journal.plan = Outing(
                destination: candidate.destination, timeZone: candidate.timeZone, quest: quest, partySize: journal.filters.headcount)
        }
        journal.candidate = nil
        error = nil
    }

    func sharePlan() async {
        guard !saving, journal.candidate == nil, let plan = journal.plan else { return }
        if plan.status == .draft {
            guard await apply(.publish) else { return }
        } else if link == nil {
            await refresh()
        }
        guard journal.plan?.id == plan.id, link != nil else { return }
        sharing = true
    }

    @discardableResult
    func apply(_ action: Outing.Action) async -> Bool {
        guard !saving, let current = journal.plan, let next = current.applying(action) else { return false }
        error = nil
        if current.status == .draft && next.status != .proposed {
            journal.receive(next)
            return true
        }
        saving = true
        defer { saving = false }
        do {
            let (saved, url) = try await service.save(next)
            receive(saved, url)
            return true
        } catch {
            report(error)
            return false
        }
    }

    private func receive(_ plan: Outing, _ url: URL) {
        offline = false
        link = plan.status.terminal ? nil : url
        if plan.status == .completed {
            completedNotice = true; PlaceHistory(defaults: defaults).visit(plan.destination.place.id)
        }
        journal.receive(plan)
    }

    private func report(_ failure: Error) {
        if !(failure is HostFailure) { PilotServices.syncFailure() }
        error = (failure as? HostFailure)?.errorDescription ?? HostFailure.unavailable.errorDescription
    }

    func refresh() async {
        guard let old = journal.plan, old.version > 0, !saving, !reading else { return }
        reading = true
        defer { reading = false }
        do {
            let (plan, url) = try await service.read(old.id)
            guard !saving, journal.plan?.id == old.id, journal.plan?.version == old.version else { return }
            if plan.version != old.version {
                journal.candidate = nil
                error = nil
            }
            receive(plan, url)
        } catch {
            if journal.plan?.id == old.id { offline = true }
        }
    }

    func delete(_ plan: Outing) async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        do {
            try await service.delete(plan.id)
            journal.history.removeAll { $0.id == plan.id }
        } catch { report(error) }
    }

    func setQuest(_ quest: Quest?) async -> Bool {
        guard !saving else { return false }
        if let quest {
            if quest.completed {
                guard journal.active?.id == quest.id else { return false }
            } else if journal.active != nil {
                return false
            }
        }
        if journal.standalone != nil || journal.plan == nil {
            if let quest, quest.completed {
                journal.keys.insert(Souvenir(quest: quest, venue: nil, date: .now), at: 0)
                journal.standalone = nil
            } else {
                journal.standalone = quest
            }
            return true
        }
        return await apply(.quest(quest))
    }
}
