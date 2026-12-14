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
    @State private var joining = false
    @State private var name = UserDefaults.standard.string(forKey: "displayName") ?? ""
    @State private var crewName = ""
    @State private var invite = ""
    private var code: String { session.room?.invite_code ?? "" }
    private var endsCrew: Bool { session.room != nil && session.isHost }

    private var entry: some View {
        VStack(spacing: 16) {
            Picker("Crew", selection: $joining) {
                Text("Create crew").tag(false)
                Text("Join crew").tag(true)
            }
            .pickerStyle(.segmented)
            TextField("Display name", text: $name)
                .textContentType(.nickname)
            if joining {
                TextField("Invite code", text: $invite)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
            } else {
                TextField("Crew name", text: $crewName)
            }
            let display = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let value = (joining ? invite : crewName).trimmingCharacters(in: .whitespacesAndNewlines)
            Button(joining ? "Join crew" : "Create crew", systemImage: "person.2") {
                copied = false
                session.enter(name: display, value: value, joining: joining)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(display.isEmpty || value.isEmpty || (joining ? value.count != 6 : value.count > 60))
            #if DEBUG
            Button("Create local debug crew") { session.startGroup() }
                .frame(minHeight: 44)
            #endif
        }
        .textFieldStyle(.roundedBorder)
        .disabled(session.saving)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    SyncNotice(session: session)
                    if session.participants.isEmpty && session.room == nil {
                        entry
                    } else {
                        if session.room != nil { invitation }
                        Divider()
                        Text("\(session.readyCount)/\(session.participants.count) ready")
                            .font(AppTheme.font(.headline, weight: .semibold))
                        ParticipantRow(participants: session.participants)
                        #if DEBUG
                        if session.room == nil && session.canManageRoster { management }
                        #endif
                        Button(endsCrew ? "Delete crew" : "Leave room", role: .destructive) { confirmingLeave = true }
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
            .confirmationDialog(endsCrew ? "Delete this crew?" : "Leave this room?", isPresented: $confirmingLeave) {
                Button(endsCrew ? "Delete crew" : "Leave room", role: .destructive) {
                    session.leaveGroup()
                    dismiss()
                }
            } message: {
                Text(endsCrew ? "This deletes the crew, its sessions and visits for everyone." : "You will leave this crew.")
            }
        }
    }

    private var invitation: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(session.room?.name ?? "Crew code")
                .font(AppTheme.font(.subheadline))
                .foregroundStyle(AppTheme.secondary)
            Text(code)
                .font(AppTheme.font(.largeTitle, weight: .semibold).monospacedDigit())
                .textSelection(.enabled)
            Text("Share this code with friends to join your crew.")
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
            Button(copied ? "Copied" : "Copy code", systemImage: copied ? "checkmark" : "doc.on.doc") {
                UIPasteboard.general.string = code
                copied = true
            }
            .buttonStyle(PrimaryButtonStyle(fill: AppTheme.neutral, foreground: AppTheme.ink))
            ShareLink(item: "Join my Plotwist crew with code \(code).") {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    #if DEBUG
    private var management: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Host controls")
                .font(AppTheme.font(.headline, weight: .semibold))
            Button("Invite a debug guest", systemImage: "person.badge.plus") {
                showingDebugCrew = true
            }
            .frame(minHeight: 44)
            .sheet(isPresented: $showingDebugCrew) { DebugCrewSheet(session: session) }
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
    #endif
}
