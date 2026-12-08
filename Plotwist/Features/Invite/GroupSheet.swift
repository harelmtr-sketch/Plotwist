import SwiftUI

struct GroupSheet: View {
    let session: SessionStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                if session.participants.isEmpty {
                    Section {
                        Button("Start demo group") {
                            session.startGroup()
                        }
                    } footer: {
                        Text("Try group readiness with simulated friends on this device.")
                    }
                } else {
                    Section("Sample invitation") {
                        LabeledContent("Demo code", value: "PLOT26")
                        Text("Sample only. This code does not send invitations or join a group.")
                            .foregroundStyle(.secondary)
                    }

                    Section("Participants") {
                        ForEach(session.participants) { participant in
                            Label {
                                LabeledContent(participant.name, value: participant.ready ? "Ready" : "Waiting")
                            } icon: {
                                Image(systemName: participant.symbol)
                            }
                        }
                    }

                    Section("Demo controls") {
                        if session.participants.count == 1 {
                            Button("Add simulated friends") { session.addDemoFriends() }
                        }
                        ForEach(session.participants.dropFirst()) { participant in
                            Button(participant.ready ? "Set \(participant.name) to waiting" : "Set \(participant.name) to ready") {
                                session.toggleReadiness(participant.id)
                            }
                        }
                        Button("Leave group", role: .destructive) {
                            session.leaveGroup()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
