import Testing
@testable import Plotwist

struct CrewTests {
    @Test func guestsNeverAdvanceTheSession() {
        for dislikes in 0...3 {
            #expect(CrewDecision.resolve(host: false, members: 3, likes: 3 - dislikes, dislikes: dislikes,
                                         alternative: true, remaining: 1) == .wait)
        }
    }

    @Test func strictMajorityAdvancesBeforeEveryoneVotes() {
        #expect(CrewDecision.resolve(host: true, members: 4, likes: 0, dislikes: 2,
                                     alternative: true, remaining: 1) == .wait)
        #expect(CrewDecision.resolve(host: true, members: 4, likes: 0, dislikes: 3,
                                     alternative: true, remaining: 0) == .advance)
        #expect(CrewDecision.resolve(host: true, members: 3, likes: 2, dislikes: 0,
                                     alternative: true, remaining: 1) == .wait)
        #expect(CrewDecision.resolve(host: true, members: 3, likes: 2, dislikes: 1,
                                     alternative: true, remaining: 0) == .approve)
    }

    @Test func tiesAndExhaustionStopAfterThreeSpins() {
        for left in [2, 1, 0] {
            for likes in [0, 1] {
                #expect(CrewDecision.resolve(host: true, members: 2, likes: likes, dislikes: 2 - likes,
                                             alternative: false, remaining: left) == (left == 0 ? .end : .lobby))
            }
        }
    }

    @Test func reconnectIgnoresEarlierAndUnpublishedDraws() {
        func pick(_ rank: Int, shown: Bool = true) -> Pick {
            Pick(id: String(rank), session_id: "session", name: "Cafe", category: "coffee",
                 lat: 1, lon: 2, distance_m: 3, rank: rank, shown_at: shown ? "now" : nil)
        }
        let round = Round(id: "session", status: "voting", spins_left: 1,
                          picks: [pick(3000), pick(2001), pick(2002, shown: false), pick(1000), pick(2000)], votes: [])
        #expect(round.current?.rank == 2001)
        #expect(round.alternative?.rank == 2002)
    }
}
