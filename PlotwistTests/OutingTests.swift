import Testing
import MapKit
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
        let results = [[a,b],[a]]
        let filters = Filters()
        #expect(filters.pick(results, excluding: [a.id])?.destination.name == "B")
        #expect(filters.pick(results, excluding: [a.id,b.id]) == nil)
        #expect(Filters(minutes: 60, transport: .walk).radius == 5000)
    }
}
