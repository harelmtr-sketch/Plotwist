import Testing
import MapKit
import SwiftUI
@testable import Plotwist

struct OutingTests {
    let park = Destination(category: .nature, name: "Bryant Park", address: "NY", latitude: 40.75, longitude: -73.98)

    @Test func onlyHostCanAdvanceAndTerminalStatesStayClosed() throws {
        let draft = Outing(destination: park, timeZone: "America/New_York")
        #expect(draft.applying(.confirm) == nil)
        var proposed = try #require(draft.applying(.publish))
        #expect(proposed.applying(.complete(questDone: false)) == nil)
        let confirmed = try #require(proposed.applying(.confirm))
        #expect(confirmed.status == .confirmed)
        proposed.replies = [Reply(id: "1", name: "Alex", answer: .declined)]
        #expect(proposed.applying(.confirm)?.status == .confirmed)
        let cancelled = try #require(proposed.applying(.cancel))
        #expect(cancelled.applying(.confirm) == nil)
        let done = try #require(confirmed.applying(.complete(questDone: false)))
        #expect(done.applying(.cancel) == nil)
        #expect(done.applying(.complete(questDone: false)) == nil)
    }

    @Test func onlyMaterialEditsResetAttendance() throws {
        var plan = Outing(status: .confirmed, revision: 1, destination: park, timeZone: "America/New_York")
        plan.replies = [Reply(id: "a", name: "A", answer: .coming)]
        let attached = try #require(plan.applying(.quest(.init(text: "Tell a story"))))
        #expect(attached.replies.count == 1)
        #expect(attached.status == .confirmed)
        let changed = try #require(attached.applying(.reschedule(.now)))
        #expect(changed.id == plan.id)
        #expect(changed.revision == 2)
        #expect(changed.replies.isEmpty)
        #expect(changed.status == .proposed)
        #expect(attached.applying(.complete(questDone: false))?.quest?.completed == false)
        #expect(attached.applying(.complete(questDone: true))?.quest?.completed == true)
    }

    @MainActor @Test func rerollsExcludeEveryShownPlaceAcrossCategories() throws {
        let a = Place(name: "A", point: park.point, distance: 20)
        let b = Place(name: "B", point: park.point, distance: 30)
        let results = [[a, b], [a]]
        let filters = Filters()
        #expect(filters.pick(results, excluding: [a.id])?.destination.name == "B")
        #expect(filters.pick(results, excluding: [a.id, b.id]) == nil)
        #expect(Filters(minutes: 60, transport: .walk).radius == 5000)
    }
}

extension OutingTests {
    @Test func completionAndCancellationHaveDistinctEffects() {
        var journal = Journal()
        var plan = Outing(status: .cancelled, destination: park, timeZone: "UTC")
        journal.receive(plan)
        #expect(journal.history.isEmpty)
        #expect(journal.keys.isEmpty)
        plan = Outing(
            status: .completed, destination: park, timeZone: "UTC", completedAt: .now,
            quest: Quest(text: "Look up", completed: true))
        journal.receive(plan)
        journal.receive(plan)
        #expect(journal.history.map(\.id) == [plan.id])
        #expect(journal.keys.count == 1)
        #expect(journal.plan == nil)
    }

    @MainActor @Test func draftAndStandaloneKeysSurviveRestart() async throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = HostStore(defaults: defaults)
        let quest = Quest(text: "Guess a song")
        store.journal.standalone = quest
        var done = quest
        done.completed = true
        _ = await store.setQuest(done)
        store.journal.candidate = Candidate(destination: park, distance: 42, timeZone: "UTC")
        await store.accept()
        let restored = HostStore(defaults: defaults)
        #expect(restored.journal.keys.map(\.id) == [quest.id])
        #expect(restored.journal.history.isEmpty)
        #expect(restored.journal.plan?.destination == park)
        #expect(restored.journal.candidate == nil)
    }

    @Test func contextualDrawsFallBackToGeneral() {
        let first = QuestDeck.draw(for: .bowling, avoiding: [])
        let second = QuestDeck.draw(for: .bowling, avoiding: [first])
        #expect(first != second)
        let fallback = QuestDeck.draw(for: .bowling, avoiding: [first, second])
        #expect(QuestDeck.general.contains { fallback == "One person has to " + $0 + "." })
    }
}

extension OutingTests {
    @MainActor @Test func duplicateCompletionDoesNotCreateAnotherKey() async {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = HostStore(defaults: defaults)
        var quest = Quest(text: "Name the outing")
        store.journal.standalone = quest
        let replaced = await store.setQuest(Quest(text: "Another challenge"))
        #expect(!replaced)
        quest.completed = true
        _ = await store.setQuest(quest)
        _ = await store.setQuest(quest)
        #expect(store.journal.keys.count == 1)
        #expect(store.journal.active == nil)
    }
}

@MainActor
private struct UnavailableInvitations: OutingService {
    func read(_ id: UUID) async throws -> (Outing, URL) { throw HostFailure.unavailable }
    func save(_ plan: Outing) async throws -> (Outing, URL) { throw HostFailure.unavailable }
    func delete(_ id: UUID) async throws { throw HostFailure.unavailable }
}

extension OutingTests {
    @MainActor @Test func failedPublishAndCompletionKeepLastAcknowledgedState() async {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = HostStore(defaults: defaults, service: UnavailableInvitations())
        store.journal.plan = Outing(destination: park, timeZone: "UTC")
        let published = await store.apply(.publish)
        #expect(!published)
        #expect(store.link == nil)
        #expect(store.journal.plan?.status == .draft)
        #expect(store.error != nil)
        store.journal.plan = Outing(status: .confirmed, version: 2, revision: 1, destination: park, timeZone: "UTC")
        let completed = await store.apply(.complete(questDone: false))
        #expect(!completed)
        #expect(store.journal.plan?.status == .confirmed)
        #expect(store.journal.history.isEmpty)
        await store.refresh()
        #expect(store.offline)
    }
}

@Test func sharingRequiresAnHTTPSDomainWithoutCredentialsOrPath() {
    #expect(BuildSettings.publicOrigin("https://invite.example.com")?.host == "invite.example.com")
    for bad in ["http://invite.example.com", "https://localhost", "https://api.localhost",
                "https://127.0.0.1", "https://[::1]", "https://user@example.com",
                "https://example.com/", "https://example.com?redirect", "https://example.com#test"] {
        #expect(BuildSettings.publicOrigin(bad) == nil)
    }
}

extension OutingTests {
    @MainActor @Test func dismissalKeepsExclusionsAndPartySurvivesRestart() async throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = HostStore(defaults: defaults)
        let candidate = Candidate(destination: park, distance: 10, timeZone: "UTC")
        store.journal.candidate = candidate
        store.journal.shown.insert(park.place.id)
        store.dismissCandidate()
        let restored = HostStore(defaults: defaults)
        #expect(restored.journal.candidate == nil)
        #expect(restored.journal.shown.contains(park.place.id))
        #expect(restored.journal.filters.headcount == 2)
        restored.journal.filters.partySize = 5
        restored.journal.candidate = candidate
        await restored.accept()
        let plan = try #require(HostStore(defaults: defaults).journal.plan)
        #expect(plan.partySize == 5)
        #expect(plan.applying(.resize(0)) == nil)
        let confirmed = try #require(plan.applying(.publish)?.applying(.confirm))
        let edited = try #require(confirmed.applying(.resize(1)))
        #expect(edited.status == .confirmed && edited.revision == confirmed.revision)
        #expect(edited.applying(.complete(questDone: false))?.partySize == 1)
    }
}

extension OutingTests {
    @MainActor @Test func budgetPrioritizesEligibleCategoriesWithFallback() throws {
        var filters = Filters(preferFree: true)
        #expect(filters.budget == .free)
        let cafe = Place(name: "Cafe", point: park.point, distance: 20)
        let garden = Place(name: "Garden", point: park.point, distance: 40)
        let options = [[cafe], [], [garden]]
        #expect(filters.pick(options, excluding: [])?.destination.category == .nature)
        filters.budget = .low
        let restored = try JSONDecoder().decode(Filters.self, from: JSONEncoder().encode(filters))
        #expect(restored.pick(options, excluding: [])?.destination.category == .coffee)
        #expect(restored.pick(options, excluding: [cafe.id])?.destination.category == .nature)
    }
}

@MainActor private final class CountingSearch: PlaceSearching {
    var requests = 0
    func search(around center: CLLocationCoordinate2D, radius: Double) async throws -> [[Place]] {
        requests += 1
        return [(1...4).map { Place(name: "Cafe \($0)", point: center, distance: Double($0)) }]
    }
}

extension OutingTests {
    @MainActor @Test func rerollReusesResultsAndChangingRadiusSearchesAgain() async throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let search = CountingSearch()
        let store = HostStore(defaults: defaults, places: search)
        store.journal.filters.area = Area(name: "Midtown", latitude: 40.75, longitude: -73.98)
        for i in 1...3 {
            if i == 3 { store.journal.filters.minutes = 60 }
            store.search(reducedMotion: true)
            while store.phase != .idle { await Task.yield() }
            #expect(store.journal.shown.count == i)
            #expect(search.requests == (i == 3 ? 2 : 1))
        }
    }
}

extension OutingTests {
    @MainActor @Test func revealStaysOnCandidateAndFailedShareKeepsQuestFreeDraft() async throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = HostStore(defaults: defaults, service: UnavailableInvitations(), places: CountingSearch())
        store.journal.filters.area = Area(name: "Midtown", latitude: 40.75, longitude: -73.98)
        store.search(reducedMotion: true)
        while store.phase != .idle { await Task.yield() }
        let place = try #require(store.journal.candidate?.destination)
        #expect(store.journal.plan == nil)
        #expect(store.journal.candidate?.destination == place)
        await store.sharePlan()
        #expect(!store.sharing)
        await store.accept()
        #expect(!store.journal.canDrawQuest)
        #expect(store.journal.candidate == nil)
        await store.sharePlan()
        #expect(!store.sharing)
        #expect(store.link == nil)
        let restored = HostStore(defaults: defaults)
        #expect(restored.journal.plan?.status == .draft)
        #expect(restored.journal.plan?.destination == place)
        #expect(restored.journal.active == nil)
    }

    @MainActor @Test func existingQuestCannotBeOverwritten() async throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = HostStore(defaults: defaults, places: CountingSearch())
        let existing = Quest(text: "Meet a regular.")
        store.journal.standalone = existing
        store.journal.filters.area = Area(name: "Midtown", latitude: 40.75, longitude: -73.98)
        store.search(reducedMotion: true)
        while store.phase != .idle { await Task.yield() }
        let replaced = await store.setQuest(Quest(text: "Another quest"))
        #expect(!replaced)
        await store.accept()
        #expect(store.journal.active == existing)
    }

    @MainActor @Test func onlyConfirmedOutingsCanDrawAndPinOneQuest() async throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = HostStore(defaults: defaults, service: UnavailableInvitations())
        let quest = Quest(text: "One person has to meet a local.")
        #expect(store.journal.keys.isEmpty)
        let standalone = await store.setQuest(quest)
        #expect(!standalone)
        let draft = Outing(destination: park, timeZone: "UTC")
        let proposal = try #require(draft.applying(.publish))
        for plan in [draft, proposal] {
            store.journal.plan = plan
            #expect(!store.journal.canDrawQuest)
            #expect(plan.applying(.quest(quest)) == nil)
        }
        let locked = try #require(proposal.applying(.confirm))
        store.journal.plan = locked
        #expect(store.journal.canDrawQuest)
        let failed = await store.setQuest(quest)
        #expect(!failed)
        #expect(store.journal.active == nil)
        let pinned = try #require(locked.applying(.quest(quest)))
        store.journal.receive(pinned)
        #expect(!store.journal.canDrawQuest)
        #expect(pinned.applying(.quest(Quest(text: "Second"))) == nil)
        #expect(HostStore(defaults: defaults).journal.active == quest)
        var done = quest
        done.completed = true
        store.journal.receive(try #require(pinned.applying(.quest(done))))
        #expect(store.journal.keys.map(\.id) == [quest.id])
        #expect(HostStore(defaults: defaults).journal.keys.first?.category == .nature)
        #expect(store.journal.canDrawQuest)
        store.journal.receive(try #require(locked.applying(.reschedule(.now))))
        #expect(!store.journal.canDrawQuest)
    }

    @Test func olderAssignmentsLoseThePrefixWithoutChangingStoredText() {
        let original = "Last to arrive • Ask a regular what to order."
        let quest = Quest(text: original)
        #expect(quest.displayText == "Ask a regular what to order.")
        #expect(quest.text == original)
    }

    @MainActor @Test func eachCategoryHasShortDistinctDaresWithoutPlayerLabels() throws {
        for kind in Activity.Kind.outings {
            let deck = try #require(QuestDeck.themed[kind])
            var seen = Set<String>()
            for _ in deck {
                let text = QuestDeck.draw(for: kind, avoiding: seen)
                #expect(deck.contains { text == "One person has to " + $0 + "." })
                #expect(text.count <= 64)
                #expect(!text.contains("•"))
                #expect(seen.insert(text).inserted)
            }
        }
    }
}

@Test func hostedInviteUsesOnlyTheGuestFragment() {
    let origin = "https://harelmtr-sketch.github.io"
    let token = String(repeating: "a", count: 43)
    let url = BuildSettings.inviteURL(origin: origin, path: "/p/" + token)
    #expect(url?.absoluteString == origin + "/Plotwist/#" + token)
    #expect(BuildSettings.inviteURL(origin: origin, path: "/p/../other") == nil)
    #expect(BuildSettings.inviteURL(origin: "http://localhost", path: "/p/" + token) == nil)
}

private enum Spot: Equatable {
    case host(Reply.Answer), guest(String, Reply.Answer), open(Int)
}

private func spots(_ roster: VoteRoster) -> [Spot] {
    roster.seats.map {
        switch $0 {
        case .host(let answer): .host(answer)
        case .guest(let reply): .guest(reply.id, reply.answer)
        case .open(let index): .open(index)
        }
    }
}

extension OutingTests {
    @Test func rosterSeatsHostThenRepliesInServerOrderAndCountsOnlyComing() {
        let replies = [
            Reply(id: "c", name: "Cam", answer: .unavailable),
            Reply(id: "a", name: "Ari", answer: .coming),
            Reply(id: "b", name: "Bo", answer: .declined),
        ]
        let plan = Outing(status: .proposed, revision: 1, destination: park, timeZone: "UTC", replies: replies, partySize: 6)
        let roster = VoteRoster(plan: plan, headcount: 2)
        #expect(spots(roster) == [
            .host(.coming), .guest("c", .unavailable), .guest("a", .coming), .guest("b", .declined), .open(0), .open(1),
        ])
        #expect(roster.coming == 2)
        #expect(roster.total == 6)
    }

    @Test func rosterFallsBackToHeadcountOnlyWithoutAPartySize() {
        let unsized = VoteRoster(plan: Outing(destination: park, timeZone: "UTC"), headcount: 4)
        #expect(spots(unsized) == [.host(.coming), .open(0), .open(1), .open(2)])
        #expect(unsized.coming == 1)
        let sized = VoteRoster(plan: Outing(destination: park, timeZone: "UTC", partySize: 3), headcount: 4)
        #expect(spots(sized) == [.host(.coming), .open(0), .open(1)])
        let solo = VoteRoster(plan: Outing(destination: park, timeZone: "UTC", partySize: 1), headcount: 4)
        #expect(spots(solo) == [.host(.coming)])
        #expect(solo.total == 1)
    }

    @Test func overflowRepliesAllKeepSeatsAndOpenSeatsNeverGoNegative() {
        let replies = (1...4).map { Reply(id: "\($0)", name: "Guest \($0)", answer: $0 == 3 ? .declined : .coming) }
        let crowded = Outing(status: .proposed, revision: 1, destination: park, timeZone: "UTC", replies: replies, partySize: 2)
        let roster = VoteRoster(plan: crowded, headcount: 9)
        #expect(spots(roster) == [
            .host(.coming), .guest("1", .coming), .guest("2", .coming), .guest("3", .declined), .guest("4", .coming),
        ])
        #expect(roster.total == 5)
        #expect(roster.coming == 4)
        let exact = Outing(destination: park, timeZone: "UTC", replies: [replies[0]], partySize: 2)
        #expect(spots(VoteRoster(plan: exact, headcount: 9)) == [.host(.coming), .guest("1", .coming)])
        let empty = VoteRoster(plan: Outing(destination: park, timeZone: "UTC"), headcount: 0)
        #expect(spots(empty) == [.host(.coming)])
        #expect(empty.coming == 1)
    }

    @Test func materialEditClearsVotesWhileResizeKeepsThem() throws {
        let replies = [Reply(id: "a", name: "Ari", answer: .coming), Reply(id: "b", name: "Bo", answer: .declined)]
        let plan = Outing(status: .confirmed, revision: 1, destination: park, timeZone: "UTC", replies: replies, partySize: 3)
        #expect(VoteRoster(plan: plan, headcount: 2).coming == 2)
        let resized = try #require(plan.applying(.resize(4)))
        #expect(spots(VoteRoster(plan: resized, headcount: 2)) == [
            .host(.coming), .guest("a", .coming), .guest("b", .declined), .open(0),
        ])
        let moved = try #require(plan.applying(.reschedule(.now)))
        #expect(moved.revision == 2)
        let roster = VoteRoster(plan: moved, headcount: 2)
        #expect(spots(roster) == [.host(.coming), .open(0), .open(1)])
        #expect(roster.coming == 1)
    }
}

extension OutingTests {
    @Test func everyCategoryHasItsOwnExactArtColor() {
        let expected: [Activity.Kind: UInt32] = [
            .bowling: 0xFF5A5A, .coffee: 0xC8966A, .nature: 0x4CC97A, .food: 0xFF9A3C,
            .cinema: 0xB784FF, .pool: 0x35C2B0, .beach: 0x4AA8FF, .arcade: 0xFF6FB5,
            .museum: 0x8F9BFF, .miniGolf: 0xA8E05F, .market: 0xF0C65A, .theater: 0xD88FE5,
            .library: 0x65D6EA,
        ]
        #expect(Set(expected.keys) == Set(Activity.Kind.allCases))
        let rendered = Activity.Kind.allCases.map { kind in
            let color = kind.artColor.resolve(in: EnvironmentValues())
            let hex = [color.red, color.green, color.blue].reduce(UInt32(0)) { $0 << 8 | UInt32(($1 * 255).rounded()) }
            #expect(hex == expected[kind], "\(kind)")
            #expect(color.opacity == 1)
            return hex
        }
        #expect(Set(rendered).count == Activity.Kind.allCases.count)
    }
}
