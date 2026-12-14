import SwiftUI

struct ParticipantRow: View {
    let participants: [SessionStore.Participant]
    var votes: [String: SessionStore.Vote]?
    var invite: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(participants) { participant in
                        ParticipantAvatar(participant: participant, status: status(for: participant))
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.85).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 2)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)

            if let invite {
                Button(action: invite) { Image(systemName: "person.badge.plus").frame(width: 44, height: 44) }
                    .inviteStyle()
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Invite friends")
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : AppTheme.spring, value: participants.map(\.id))
    }

    private func status(for participant: SessionStore.Participant) -> ParticipantStatus {
        guard let votes else { return participant.ready ? .ready : .waiting }
        switch votes[participant.id] {
        case .like: return .like
        case .dislike: return .dislike
        case nil: return .pending
        }
    }
}

extension View {
    @ViewBuilder func inviteStyle() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
    }
}
