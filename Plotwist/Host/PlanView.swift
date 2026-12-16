import SwiftUI

struct PlanView: View {
    let plan: Outing
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var cancelling = false
    @State private var finishing = false
    @State private var scheduling = false
    @State private var time = Date.now.addingTimeInterval(3600)

    var body: some View {
        Group {
            if plan.status == .confirmed { Label("Confirmed", systemImage: "checkmark.circle.fill").foregroundStyle(Color.twist) }
            if store.offline {
                Button("Offline · Retry sync") { Task { await store.refresh() } }
            }
            Label(plan.destination.category.title, systemImage: plan.destination.category.art).foregroundStyle(Color.mist)
            Venue(destination: plan.destination)
            if plan.status == .draft {
                Button { editTime() } label: {
                    HStack {
                        Label(plan.timeLabel, systemImage: "calendar")
                        Spacer()
                        Text(plan.meetingAt == nil ? "Set a time" : "Edit")
                    }.frame(minHeight: 44)
                }
            } else {
                Label(plan.timeLabel, systemImage: "calendar")
            }
            if let quest = plan.quest {
                Button { store.questSheet = true } label: {
                    Label(quest.text, systemImage: quest.completed ? "checkmark.circle" : "key.fill")
                        .multilineTextAlignment(.leading).padding(16).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.panel, in: .rect(cornerRadius: 14))
                }.disabled(quest.completed)
            } else {
                Button("Add a side quest", systemImage: "key") { store.questSheet = true }.frame(minHeight: 44)
            }
            if plan.status != .draft { attendance }
            Spacer(minLength: 8)
            if store.saving { ProgressView().frame(maxWidth: .infinity) }
            if plan.status == .draft {
                Text(InvitationService.local ? "Local test link · Only available on this Mac." : "Anyone with the link can view and respond.")
                    .font(.footnote).foregroundStyle(Color.mist)
                Button("Share plan") {
                    Task { if await store.apply(.publish) { store.sharing = true } }
                }.buttonStyle(GoldButton())
            } else if plan.status == .confirmed {
                Button("Complete adventure") { finishing = true }.buttonStyle(GoldButton())
            } else {
                Button("Confirm outing") { Task { await store.apply(.confirm) } }.buttonStyle(GoldButton())
            }
            HStack {
                Menu("Change plan") {
                    Button("Reveal another destination") { store.search(reducedMotion: reduced) }
                    Button("Edit meeting time") { editTime() }
                    if plan.quest?.completed != true {
                        Button("Edit quest") { store.questSheet = true }
                    }
                    Button(plan.status == .draft ? "Discard draft" : "Cancel outing", role: .destructive) { cancelling = true }
                }
                Spacer()
                if plan.status != .draft {
                    Button("Share again", systemImage: "square.and.arrow.up") {
                        Task {
                            if store.link == nil { await store.refresh() }
                            if store.link != nil { store.sharing = true }
                        }
                    }
                }
            }.frame(minHeight: 44)
        }
        .disabled(store.saving)
        .confirmationDialog("Cancel this outing? It won’t appear in History.", isPresented: $cancelling, titleVisibility: .visible) {
            Button("Cancel outing", role: .destructive) { Task { await store.apply(.cancel) } }
            Button("Keep plan", role: .cancel) {}
        }
        .confirmationDialog("Did you go?", isPresented: $finishing, titleVisibility: .visible) {
            if plan.quest?.completed == false {
                Button("Yes, and we finished the quest") { Task { await store.apply(.complete(questDone: true)) } }
                Button("Yes, without finishing the quest") { Task { await store.apply(.complete(questDone: false)) } }
            } else {
                Button("Yes, complete adventure") { Task { await store.apply(.complete(questDone: false)) } }
            }
        }
        .sheet(isPresented: $scheduling) {
            NavigationStack {
                Form {
                    DatePicker("Meet at", selection: $time).environment(\.timeZone, plan.zone)
                    Text(plan.timeZone)
                    if plan.version > 0 { Text("Changing the time asks guests to confirm again.") }
                    Button("Leave time TBD") { saveTime(nil) }
                    if let error = store.error { Text(error) }
                }
                .navigationTitle("Meeting time").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { scheduling = false } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { saveTime(time) } }
                }.disabled(store.saving)
            }
        }
    }

    private func editTime() {
        time = plan.meetingAt ?? .now.addingTimeInterval(3600)
        scheduling = true
    }

    private func saveTime(_ date: Date?) {
        Task { if await store.apply(.reschedule(date)) { scheduling = false } }
    }

    private var attendance: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(plan.replies.isEmpty ? "Waiting for responses" : "Guest replies").font(.headline)
            HStack(alignment: .top) {
                ForEach(Reply.Answer.allCases, id: \.self) { answer in
                    VStack {
                        Text("\(plan.replies.filter { $0.answer == answer }.count)").font(.title2.bold())
                        Text(answer.label).font(.caption).foregroundStyle(Color.mist)
                    }.frame(maxWidth: .infinity)
                }
            }.padding().background(Color.panel, in: .rect(cornerRadius: 14))
            if plan.previousCount > 0 { Text("\(plan.previousCount) previously responded · Awaiting reconfirmation").font(.footnote) }
            ForEach(plan.replies) { reply in
                HStack {
                    Text(reply.name)
                    Spacer()
                    Text(reply.answer.label).foregroundStyle(Color.mist)
                }
            }
        }
    }
}
