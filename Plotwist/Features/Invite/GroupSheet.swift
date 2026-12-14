import SwiftUI
import UIKit

struct GroupSheet: View {
    let session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false
    @State private var confirmingLeave = false
    #if DEBUG
    @State private var showingDebugCrew = false
    #endif
    private let code = "PLOT26"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if session.participants.isEmpty {
                        Text("Create a local demo room to try spinning and voting with simulated friends.")
                            .foregroundStyle(AppTheme.secondary)
                        Button("Create a demo room", systemImage: "person.2") {
                            copied = false
                            session.startGroup()
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    } else {
                        invitation
                        Divider()
                        Text("\(session.readyCount)/\(session.participants.count) ready")
                            .font(AppTheme.font(.headline, weight: .semibold))
                        ParticipantRow(participants: session.participants)
                        if session.canManageRoster {
                            management
                        }
                        Button("Leave room", role: .destructive) { confirmingLeave = true }
                            .foregroundStyle(AppTheme.red)
                            .frame(minHeight: 44)
                    }
                }
                .padding(24)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .background { AppBackground() }
            .navigationTitle("Invite friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Leave this room?", isPresented: $confirmingLeave) {
                Button("Leave room", role: .destructive) {
                    session.leaveGroup()
                    dismiss()
                }
            } message: {
                Text("The current wheel session will end.")
            }
        }
    }

    private var invitation: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Room code")
                .font(AppTheme.font(.subheadline))
                .foregroundStyle(AppTheme.secondary)
            Text(code)
                .font(AppTheme.font(.largeTitle, weight: .semibold).monospacedDigit())
                .textSelection(.enabled)
            Text("You can share this code. Joining and voting are simulated on this iPhone.")
                .font(AppTheme.font(.subheadline))
                .foregroundStyle(AppTheme.secondary)
            ViewThatFits {
                HStack { sharingActions }
                VStack { sharingActions }
            }
        }
    }

    private var sharingActions: some View {
        Group {
            Button(copied ? "Copied" : "Copy code", systemImage: copied ? "checkmark" : "document.on.document") {
                UIPasteboard.general.string = code
                copied = true
            }
            .buttonStyle(PrimaryButtonStyle(fill: AppTheme.neutral, foreground: AppTheme.ink))
            ShareLink(item: "Plotwist demo room: \(code). This code is a preview for the local demo.") {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var management: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Host controls")
                .font(AppTheme.font(.headline, weight: .semibold))
            #if DEBUG
            Button("Invite a debug guest", systemImage: "person.badge.plus") {
                showingDebugCrew = true
            }
            .frame(minHeight: 44)
            .sheet(isPresented: $showingDebugCrew) { DebugCrewSheet(session: session) }
            #endif
            if !session.availableFriends.isEmpty {
                Menu("Simulate a friend joining", systemImage: "person.badge.plus") {
                    ForEach(session.availableFriends) { friend in
                        Button(friend.name) { session.addDemoFriend(friend.id) }
                    }
                }
                .frame(minHeight: 44)
            }
            ForEach(session.participants.dropFirst()) { friend in
                Menu(friend.name, systemImage: "ellipsis.circle") {
                    Button(friend.ready ? "Mark as waiting" : "Mark as ready") {
                        session.toggleReadiness(friend.id)
                    }
                    Button("Simulate leaving", role: .destructive) {
                        session.removeDemoFriend(friend.id)
                    }
                }
                .frame(minHeight: 44)
                .accessibilityLabel("Manage \(friend.name)")
            }
        }
    }
}
