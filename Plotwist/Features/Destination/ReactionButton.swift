import SwiftUI

struct ReactionButton: View {
    let vote: SessionStore.Vote
    let selected: Bool
    let onVote: () -> Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var trigger = 0

    private var likes: Bool { vote == .like }
    private var symbol: String { likes ? "hand.thumbsup.fill" : "hand.thumbsdown.fill" }
    private var color: Color { likes ? AppTheme.green : AppTheme.red }

    private struct Burst {
        var rise = 0.0
        var scale = 0.85
        var rotation = 0.0
        var opacity = 0.0
    }

    var body: some View {
        Button(likes ? "Like" : "Dislike", systemImage: symbol) {
            if onVote(), !reduceMotion { trigger += 1 }
        }
        .buttonStyle(PrimaryButtonStyle(
            fill: selected ? (likes ? AppTheme.softGreen : AppTheme.softRed) : AppTheme.neutral,
            foreground: selected ? color : AppTheme.ink
        ))
        .animation(.easeOut(duration: 0.15), value: selected)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .overlay {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(color)
                .keyframeAnimator(initialValue: Burst(), trigger: trigger) { icon, value in
                    icon.opacity(value.opacity)
                        .scaleEffect(value.scale)
                        .rotationEffect(.degrees(value.rotation))
                        .offset(y: value.rise)
                } keyframes: { _ in
                    KeyframeTrack(\.rise) {
                        MoveKeyframe(0)
                        CubicKeyframe(-70, duration: 0.75)
                    }
                    KeyframeTrack(\.scale) {
                        MoveKeyframe(0.85)
                        SpringKeyframe(1.25, duration: 0.24)
                        CubicKeyframe(1, duration: 0.51)
                    }
                    KeyframeTrack(\.rotation) {
                        MoveKeyframe(0)
                        CubicKeyframe(likes ? -15 : 15, duration: 0.75)
                    }
                    KeyframeTrack(\.opacity) {
                        MoveKeyframe(1)
                        LinearKeyframe(1, duration: 0.16)
                        CubicKeyframe(0, duration: 0.59)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
