import SwiftUI

struct WheelDisc: View {
    let activities: [Activity]
    let unavailable: Set<Int>
    let highlightedIndex: Int?
    let rotation: Double

    #if DEBUG && targetEnvironment(simulator)
    // The 26.3 simulator can have a stale font registry pointing at a missing Core font.
    private static let simulatorEmoji: CTFontDescriptor? = {
        guard let root = ProcessInfo.processInfo.environment["SIMULATOR_ROOT"] else { return nil }
        let fonts = URL(filePath: root).appending(path: "System/Library/Fonts")
        guard !FileManager.default.fileExists(atPath: fonts.appending(path: "Core/AppleColorEmoji.ttc").path) else {
            return nil
        }
        let url = fonts.appending(path: "CoreAddition/AppleColorEmoji-160px.ttc")
        let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
        return descriptors?.first
    }()
    #endif

    private func emojiFont(size: CGFloat) -> Font {
        #if DEBUG && targetEnvironment(simulator)
        if let descriptor = Self.simulatorEmoji {
            return Font(CTFontCreateWithFontDescriptor(descriptor, size, nil))
        }
        #endif
        return .system(size: size)
    }

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2
            let sliceAngle = WheelGeometry.sliceAngle(count: activities.count)
            var separators = Path()

            for (index, activity) in activities.enumerated() {
                context.opacity = unavailable.contains(index) ? 0.3 : 1
                let start = Angle.degrees(WheelGeometry.sliceStart(index: index, count: activities.count))
                let end = Angle.degrees(start.degrees + sliceAngle)
                let middle = Angle.degrees(start.degrees + sliceAngle / 2)

                var wedge = Path()
                wedge.move(to: center)
                wedge.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: false)
                wedge.closeSubpath()
                context.fill(wedge, with: .color(Color(
                    red: Double((activity.color >> 16) & 0xFF) / 255,
                    green: Double((activity.color >> 8) & 0xFF) / 255,
                    blue: Double(activity.color & 0xFF) / 255
                )))
                if let highlightedIndex, highlightedIndex != index {
                    context.fill(wedge, with: .color(.black.opacity(0.16)))
                }

                separators.move(to: center)
                separators.addLine(to: CGPoint(
                    x: center.x + radius * cos(start.radians),
                    y: center.y + radius * sin(start.radians)
                ))

                var emojiContext = context
                emojiContext.translateBy(
                    x: center.x + radius * 0.68 * cos(middle.radians),
                    y: center.y + radius * 0.68 * sin(middle.radians)
                )
                emojiContext.rotate(by: .degrees(-rotation))
                emojiContext.draw(Text(activity.emoji).font(emojiFont(size: radius * 0.2)), at: .zero)
            }

            context.opacity = 1
            context.stroke(separators, with: .color(.white), lineWidth: 2)
        }
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
