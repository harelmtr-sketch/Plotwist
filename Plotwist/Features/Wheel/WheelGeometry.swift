import Foundation

enum WheelGeometry {
    static func sliceAngle(count: Int) -> Double {
        360 / Double(count)
    }

    static func sliceStart(index: Int, count: Int) -> Double {
        -90 + Double(index) * sliceAngle(count: count)
    }

    static func landingAngle(from current: Double, index: Int, count: Int, direction: Double) -> Double {
        let target = -(Double(index) + 0.5) * sliceAngle(count: count)
        let delta = positiveModulo((target - current) * direction, 360)
        return current + direction * (6 * 360 + delta)
    }

    static func selectedIndex(at angle: Double, count: Int) -> Int {
        Int(positiveModulo(-angle, 360) / sliceAngle(count: count))
    }

    private static func positiveModulo(_ value: Double, _ modulus: Double) -> Double {
        let remainder = value.truncatingRemainder(dividingBy: modulus)
        return remainder < 0 ? remainder + modulus : remainder
    }
}
