import SwiftUI

struct ParticipantAvatar: View {
    let participant: SessionStore.Participant
    let status: ParticipantStatus

    private var avatar: Image {
        #if DEBUG
        if participant.debugCoordinate != nil { return Image(systemName: "person.circle.fill") }
        #endif
        if UUID(uuidString: participant.id) != nil { return Image(systemName: "person.circle.fill") }
        return Image("profile-\(participant.id)")
    }

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "crown.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(AppTheme.gold)
                .opacity(participant.isHost ? 1 : 0)
                .accessibilityHidden(true)

            avatar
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
        .accessibilityLabel("\(participant.name), \(participant.isHost ? "host, " : "")\(status.label)")
    }
}
