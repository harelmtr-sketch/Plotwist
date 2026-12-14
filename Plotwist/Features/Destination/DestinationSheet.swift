import SwiftUI
import UIKit

struct DestinationSheet: View {
    let session: SessionStore
    @Environment(\.dismiss) private var dismiss

    private var resolved: Bool { session.phase == .committed || session.phase == .ended }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(heading)
                    .font(AppTheme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(AppTheme.secondary)
                if let place = session.place, let index = session.selection {
                    Button {
                        place.getDirections(by: session.transportation)
                    } label: {
                        DestinationSummary(activity: Activity.wheel[index], place: place)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Get directions")
                }
                #if DEBUG
                if let origin = session.origin {
                    Text(origin.label)
                        .font(AppTheme.font(.caption))
                        .foregroundStyle(AppTheme.secondary)
                }
                #endif
                if session.usingDemoLocation { LocationNotice() }
                ParticipantRow(participants: session.crew, votes: session.votes)
                Text("\(session.voteCount)/\(session.voterCount) voted · \(session.likeCount) liked")
                    .font(AppTheme.font(.subheadline))
                    .accessibilityAddTraits(.updatesFrequently)

                HStack(spacing: 10) {
                    reaction(.like)
                    reaction(.dislike)
                }
                .disabled(session.phase != .revealed || session.saving)

                SyncNotice(session: session)
                #if DEBUG
                if session.room == nil, session.phase == .revealed, session.participants.count > 1 {
                    Menu("Simulate friend votes", systemImage: "person.2") {
                        ForEach(session.participants.dropFirst()) { friend in
                            Menu(friend.name) {
                                Button("Like", systemImage: "hand.thumbsup.fill") { session.vote(.like, as: friend.id) }
                                Button("Dislike", systemImage: "hand.thumbsdown.fill") { session.vote(.dislike, as: friend.id) }
                            }
                        }
                    }
                    .frame(minHeight: 44)
                }

                #endif
                Text(session.remaining == 1 ? "1 spin left" : "\(session.remaining) spins left")
                    .font(AppTheme.font(.footnote))
                    .foregroundStyle(AppTheme.secondary)
                if session.isHost, session.phase == .revealed, session.remaining > 0 {
                    Button("Back to wheel for another spin", systemImage: "arrow.clockwise") {
                        session.returnToWheel()
                    }
                    .frame(minHeight: 44)
                }
                if resolved && session.isHost {
                    Button(session.phase == .ended ? "End session" : "Start a new session") {
                        session.reset()
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .background { AppBackground() }
        .onChange(of: session.phase) { _, phase in
            if phase == .ready || phase == .assembling { dismiss() }
        }
    }

    private var heading: String {
        switch session.phase {
        case .committed: "Approved · Get directions"
        case .ended: "No destination picked"
        case .ready: "Let's spin again"
        default: "Tap the place for directions"
        }
    }

    private func reaction(_ vote: SessionStore.Vote) -> some View {
        ReactionButton(vote: vote, selected: session.votes[session.myID] == vote) {
            guard session.vote(vote) else { return false }
            if session.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
            return true
        }
    }
}
