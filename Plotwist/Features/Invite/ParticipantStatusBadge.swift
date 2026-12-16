import SwiftUI

enum ParticipantStatus: Equatable {
    case waiting, ready, pending, like, dislike, unavailable

    var symbol: String {
        switch self {
        case .unavailable: "minus"
        case .waiting: "clock"
        case .ready: "checkmark"
        case .pending: "ellipsis"
        case .like: "hand.thumbsup.fill"
        case .dislike: "hand.thumbsdown.fill"
        }
    }

    var label: String {
        switch self {
        case .unavailable: "Unavailable"
        case .waiting: "Waiting"
        case .ready: "Ready"
        case .pending: "Vote pending"
        case .like: "Liked"
        case .dislike: "Disliked"
        }
    }

    var color: Color {
        switch self {
        case .waiting, .pending, .unavailable: Color(white: 0.43)
        case .ready, .like: AppTheme.green
        case .dislike: AppTheme.red
        }
    }
}

struct ParticipantStatusBadge: View {
    let status: ParticipantStatus
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(systemName: status.symbol)
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(.white)
            .contentTransition(.symbolEffect(.replace))
            .frame(width: 18, height: 18)
            .background(status.color, in: Circle())
            .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
            .animation(reduceMotion ? .easeOut(duration: 0.15) : AppTheme.spring, value: status)
            .accessibilityHidden(true)
    }
}
