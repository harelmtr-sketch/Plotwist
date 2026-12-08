import SwiftUI

struct PrimaryButtonStyle: ButtonStyle {
    var fill = AppTheme.ink
    var foreground = AppTheme.white
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppTheme.font(.body, weight: .semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(foreground)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(isEnabled ? (configuration.isPressed ? 0.9 : 1) : 0.55)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : AppTheme.spring, value: configuration.isPressed)
    }
}
