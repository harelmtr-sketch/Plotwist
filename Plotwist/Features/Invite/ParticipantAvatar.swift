import SwiftUI

struct ParticipantAvatar: View {
    let participant: SessionStore.Participant
    let status: ParticipantStatus

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "crown.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.gold)
                .opacity(participant.id == SessionStore.hostID ? 1 : 0)
                .accessibilityHidden(true)

            Image("profile-\(participant.id)")
                .resizable()
                .scaledToFill()
                .frame(width: 52, height: 52)
                .clipShape(Circle())
                .overlay(alignment: .bottomTrailing) {
                    ParticipantStatusBadge(status: status)
                        .offset(x: 2, y: 2)
                }
                .accessibilityHidden(true)

            Text(participant.name)
                .font(AppTheme.font(.caption))
                .lineLimit(1)
        }
        .frame(minWidth: 64)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(participant.name), \(participant.id == SessionStore.hostID ? "host, " : "")\(status.label)")
    }
}
