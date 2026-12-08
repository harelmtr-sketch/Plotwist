import SwiftUI

struct WheelDisc: View {
    let activities: [Activity]
    let highlightedIndex: Int?
    let rotation: Double

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2
            let sliceAngle = WheelGeometry.sliceAngle(count: activities.count)
            var separators = Path()

            for (index, activity) in activities.enumerated() {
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
                emojiContext.draw(Text(activity.emoji).font(.system(size: radius * 0.2)), at: .zero)
            }

            context.stroke(separators, with: .color(.white), lineWidth: 2)
        }
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
