import SwiftUI
import UIKit

struct DestinationSheet: View {
    let destination: MockDestination
    let session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var resolved: Bool { session.phase == .committed || session.phase == .ended }
    private var wasRejected: Bool { session.phase == .ready && session.selection == nil }
    private var roster: [SessionStore.Participant] {
        session.participants.isEmpty
            ? [.init(id: SessionStore.hostID, name: "You", ready: true)]
            : session.participants
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(heading)
                    .font(AppTheme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(AppTheme.secondary)
                DestinationSummary(destination: destination)
                ParticipantRow(participants: roster, votes: session.votes)
                Text("\(session.voteCount)/\(session.voterCount) voted · \(session.likeCount) liked")
                    .font(AppTheme.font(.subheadline))
                    .accessibilityAddTraits(.updatesFrequently)

                HStack(spacing: 10) {
                    reaction(.like)
                    reaction(.dislike)
                }
                .disabled(session.phase != .revealed)

                if session.phase == .revealed, session.participants.count > 1 {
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

                Text(session.remaining == 1 ? "1 spin left" : "\(session.remaining) spins left")
                    .font(AppTheme.font(.footnote))
                    .foregroundStyle(AppTheme.secondary)
                if resolved {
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
        .task(id: wasRejected) {
            guard wasRejected else { return }
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 150 : 750))
            if !Task.isCancelled { dismiss() }
        }
    }

    private var heading: String {
        switch session.phase {
        case .committed: "Approved · Sample destination"
        case .ended: "No destination picked"
        case .ready: "Let's spin again"
        default: "Sample destination"
        }
    }

    private func reaction(_ vote: SessionStore.Vote) -> some View {
        ReactionButton(vote: vote, selected: session.votes[SessionStore.hostID] == vote) {
            guard session.vote(vote) else { return false }
            if session.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
            return true
        }
    }
}
