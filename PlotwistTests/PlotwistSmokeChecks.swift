import Foundation

@main
struct PlotwistSmokeChecks {
    @MainActor static func main() async throws {
        let count = Activity.wheel.count
        precondition(count == 8)
        var geometryCases = 0
        for index in 0..<count {
            for angle in [-721.7, -359, -45, -0.1, 0, 8.3, 180, 359.9, 886.8] {
                for direction in [-1.0, 1.0] {
                    let target = WheelGeometry.landingAngle(from: angle, index: index, count: count, direction: direction)
                    precondition(WheelGeometry.selectedIndex(at: target, count: count) == index)
                    precondition((target - angle) * direction >= 6 * 360)
                    precondition((target - angle) * direction < 7 * 360)
                    geometryCases += 1
                }
            }
        }

        let session = SessionStore()
        precondition(session.canSpin)
        session.demoSelection = 4
        session.beginSpin()
        session.beginSpin()
        precondition(session.selection == 4 && session.remaining == 2 && session.phase == .spinning)
        session.finishSpin()
        session.vote(.dislike)
        session.beginSpin()
        session.finishSpin()
        session.vote(.dislike)
        session.beginSpin()
        session.finishSpin()
        precondition(session.remaining == 0 && !session.canSpin)
        session.beginSpin()
        precondition(session.phase == .revealed && session.remaining == 0)
        session.vote(.dislike)
        precondition(session.phase == .ended && !session.canSpin)
        session.reset()
        precondition(session.remaining == 3 && session.selection == nil)

        session.startGroup()
        session.addDemoFriend("maya")
        session.addDemoFriend("eli")
        session.beginSpin()
        precondition(session.phase == .assembling && session.remaining == 3)
        session.toggleReadiness("you")
        session.toggleReadiness("maya")
        precondition(!session.canSpin)
        session.toggleReadiness("eli")
        precondition(session.canSpin)
        session.beginSpin(as: "maya")
        precondition(session.phase == .ready && session.remaining == 3)
        session.beginSpin(direction: -1)
        session.toggleReadiness("eli")
        precondition(session.spinDirection == -1 && session.participants.allSatisfy(\.ready))
        session.finishSpin()
        precondition(!session.canSpin)
        precondition(!session.vote(.like, as: "stranger"))
        session.vote(.like)
        session.vote(.like, as: "maya")
        precondition(session.phase == .revealed && session.voteCount == 2)
        session.vote(.dislike, as: "maya")
        session.vote(.like, as: "eli")
        precondition(session.phase == .committed && session.likeCount == 2)
        session.vote(.dislike)
        precondition(session.likeCount == 2)

        session.reset()
        session.removeDemoFriend("eli")
        session.toggleReadiness("you")
        session.toggleReadiness("maya")
        session.beginSpin()
        session.finishSpin()
        session.vote(.like)
        session.vote(.dislike, as: "maya")
        precondition(session.phase == .ready && session.selection == nil && session.remaining == 2)
        session.leaveGroup()
        precondition(session.participants.isEmpty && session.canSpin && session.remaining == 3)

        session.startGroup()
        session.addDemoFriend("maya")
        session.addDemoFriend("eli")
        session.addDemoFriend("noa")
        precondition(session.readyCount == 0 && !session.canSpin)
        session.removeDemoFriend("eli")
        session.toggleReadiness("noa")
        session.toggleReadiness("noa")
        try await Task.sleep(for: .milliseconds(2300))
        precondition(session.participants.first(where: { $0.id == "maya" })?.ready == true)
        precondition(session.participants.first(where: { $0.id == "noa" })?.ready == false)
        precondition(!session.participants.contains { $0.id == "eli" })
        precondition(session.readyCount == 1 && !session.canSpin)
        session.toggleReadiness("noa")
        session.toggleReadiness(SessionStore.hostID)
        precondition(session.canSpin)
        print("Passed \(geometryCases) landing cases and the solo and group session checks.")
    }
}
