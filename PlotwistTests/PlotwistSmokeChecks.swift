import Foundation

@main
struct PlotwistSmokeChecks {
    @MainActor static func main() {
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
        session.beginSpin()
        session.finishSpin()
        session.beginSpin()
        session.finishSpin()
        precondition(session.remaining == 0 && !session.canSpin)
        session.beginSpin()
        precondition(session.phase == .revealed && session.remaining == 0)
        session.accept()
        precondition(session.phase == .committed)
        session.reset()
        precondition(session.remaining == 3 && session.selection == nil)

        session.startGroup()
        session.addDemoFriends()
        session.beginSpin()
        precondition(session.phase == .assembling && session.remaining == 3)
        session.toggleReadiness("you")
        session.toggleReadiness("maya")
        precondition(!session.canSpin)
        session.toggleReadiness("eli")
        precondition(session.canSpin)
        session.beginSpin(direction: -1)
        session.toggleReadiness("eli")
        precondition(session.spinDirection == -1 && session.participants.allSatisfy(\.ready))
        session.finishSpin()
        session.leaveGroup()
        precondition(session.participants.isEmpty && session.canSpin && session.remaining == 3)
        print("Passed \(geometryCases) landing cases and the solo and group session checks.")
    }
}
