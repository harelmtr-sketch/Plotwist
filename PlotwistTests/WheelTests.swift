import Testing
@testable import Plotwist

struct WheelTests {
    @Test func landingInBothDirections() {
        let count = Activity.wheel.count
        #expect(count == 8)
        var geometryCases = 0
        for index in 0..<count {
            for angle in [-721.7, -359, -45, -0.1, 0, 8.3, 180, 359.9, 886.8] {
                for direction in [-1.0, 1.0] {
                    let target = WheelGeometry.landingAngle(from: angle, index: index, count: count, direction: direction)
                    #expect(WheelGeometry.selectedIndex(at: target, count: count) == index)
                    #expect((target - angle) * direction >= 6 * 360)
                    #expect((target - angle) * direction < 7 * 360)
                    geometryCases += 1
                }
            }
        }

        #expect(geometryCases == 144)
    }
}
