import SwiftUI

struct PlanView: View {
    let plan: Outing
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var cancelling = false
    @State private var finishing = false
    @State private var scheduling = false
    @State private var time = Date.now.addingTimeInterval(3600)

    @State private var questDone = false
    @State private var changes = false
    @State private var showDetails = false

    var body: some View {
        Group {
            if plan.status == .confirmed && !showDetails {
                locked
            } else {
                details
            }
        }
        .disabled(store.saving)
        .onChange(of: plan.status) { showDetails = false }
        .confirmationDialog(
            "Cancel this outing? It won’t appear in History.", isPresented: $cancelling, titleVisibility: .visible
        ) {
            Button("Cancel outing", role: .destructive) { Task { await store.apply(.cancel) } }
            Button("Keep plan", role: .cancel) {}
        }
        .sheet(isPresented: $finishing) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Did you go?").font(.title.bold())
                Text(plan.destination.name + " · " + plan.timeLabel).foregroundStyle(Color.mist)
                if let quest = plan.quest, !quest.completed {
                    Text(quest.text)
                    Picker("Quest", selection: $questDone) {
                        Text("Completed").tag(true)
                        Text("Not completed").tag(false)
                    }.pickerStyle(.segmented)
                }
                if let error = store.error { Text(error) }
                Button("Complete adventure") {
                    Task { if await store.apply(.complete(questDone: questDone)) { finishing = false } }
                }.buttonStyle(GoldButton()).disabled(store.saving)
                Button("Not yet") { finishing = false }.frame(maxWidth: .infinity, minHeight: 44)
            }.padding(20).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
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

    @ViewBuilder private var locked: some View {
        Label("Locked in", systemImage: "lock.fill")
            .font(.subheadline.weight(.semibold)).foregroundStyle(Color.twist)
            .frame(maxWidth: .infinity, minHeight: 44)
            .overlay(alignment: .trailing) {
                Button("Outing details", systemImage: "ellipsis.circle") { showDetails = true }
                    .font(.title2).labelStyle(.iconOnly).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
            }
        Spacer(minLength: 12)
        MysteryDoor(room: true, revealed: true, category: plan.destination.category)
            .frame(maxWidth: 228)
            .background { DoorLight(phase: .opening) }
            .frame(maxWidth: .infinity)
        Text(plan.destination.name)
            .font(.title2.bold()).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
        Spacer(minLength: 12)
        Button("Complete adventure") { finishing = true }.buttonStyle(GoldButton())
    }

    @ViewBuilder private var details: some View {
        HStack(spacing: 8) {
            if plan.status == .confirmed {
                Button("Close details", systemImage: "chevron.left") { showDetails = false }
                    .labelStyle(.iconOnly).frame(width: 44, height: 44)
            }
            Text(plan.status == .draft ? "Your plan" : "Your outing").font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if plan.status != .draft {
                Button("Share again", systemImage: "square.and.arrow.up") { shareAgain() }
                    .labelStyle(.iconOnly).frame(width: 44, height: 44)
            }
            Button("Change plan", systemImage: "ellipsis.circle") { changes = true }
                .labelStyle(.iconOnly).frame(width: 44, height: 44)
        }.font(.title2).foregroundStyle(.white)
            .confirmationDialog("Change plan", isPresented: $changes, titleVisibility: .visible) {
                if let link = store.link, plan.status != .draft {
                    Button("Copy invite link") {
                        UIPasteboard.general.setItems(
                            [["public.utf8-plain-text": link.absoluteString]],
                            options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(600)])
                    }
                }
                Button("Reveal another destination") { store.search(reducedMotion: reduced) }
                Button("Edit meeting time") { editTime() }
                if plan.quest?.completed != true { Button("Edit quest") { store.questSheet = true } }
                Button("Preferences") { store.preferences = true }
                Button(plan.status == .draft ? "Discard draft" : "Cancel outing", role: .destructive) {
                    cancelling = true
                }
            }
        if plan.status == .confirmed {
            Label("Confirmed", systemImage: "checkmark").foregroundStyle(Color.positive)
            if let time = plan.meetingAt, time < .now { Text("Did this happen?") }
        } else if plan.status == .proposed && !plan.replies.isEmpty {
            Text("Proposed").foregroundStyle(Color.mist)
        } else if plan.previousCount > 0 {
            Text("Plan changed · Waiting for new replies")
                .foregroundStyle(Color.mist)
        }
        if store.offline {
            Button("Offline · Retry sync") { Task { await store.refresh() } }
        }
        HStack(alignment: .top, spacing: 16) {
            CategoryBadge(category: plan.destination.category)
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.destination.category.title + (plan.version == 0 ? "" : " " + plan.destination.name)).font(
                    .headline
                ).foregroundStyle(.white)
                if plan.status == .draft { Text(plan.destination.name) } else { Text(plan.timeLabel) }
                if let size = plan.partyLabel { Text(size).foregroundStyle(Color.mist) }
                Text(plan.destination.address)
                Button {
                    plan.destination.place.getDirections(by: store.journal.filters.transport)
                } label: {
                    HStack(spacing: 8) {
                        Text("Directions"); Image(systemName: "arrow.up.right")
                    }
                }.foregroundStyle(Color.twist).frame(minHeight: 44)
            }.font(.subheadline).foregroundStyle(Color.mist)
        }
        Divider()
        if plan.status == .draft {
            Button {
                editTime()
            } label: {
                HStack {
                    Label(plan.timeLabel, systemImage: "clock").foregroundStyle(.white)
                    Spacer()
                    Text(plan.meetingAt == nil ? "Set a time" : "Edit")
                    Image(systemName: "chevron.right").foregroundStyle(Color.mist)
                }.frame(minHeight: 44)
            }
            Divider()
        } else {
            attendance
        }
        if let quest = plan.quest {
            Button {
                store.questSheet = true
            } label: {
                if plan.status == .draft {
                    PaperTag(text: quest.text, compact: true)
                } else {
                    HStack(spacing: 12) {
                        Image(systemName: quest.completed ? "checkmark.circle" : "key.horizontal")
                        Text(quest.text).lineLimit(2)
                        Spacer()
                        Image(systemName: "chevron.right")
                    }.foregroundStyle(.white).frame(minHeight: 44)
                }
            }.multilineTextAlignment(.leading).disabled(quest.completed)
            if plan.status == .draft && !quest.completed {
                Button("Edit quest") { store.questSheet = true }.frame(minHeight: 44)
            }
        } else {
            Button("Add a side quest", systemImage: "key.horizontal") { store.questSheet = true }.frame(
                minHeight: 44)
        }
        Spacer(minLength: 8)
        if store.saving { ProgressView().frame(maxWidth: .infinity) }
        if plan.status == .draft {
            Text(
                InvitationService.local
                    ? "Local test link · Only available on this Mac." : "Anyone with the link can view and respond."
            )
            .font(.footnote).foregroundStyle(Color.mist).frame(maxWidth: .infinity)
            Button("Share plan") {
                Task { await store.sharePlan() }
            }.buttonStyle(GoldButton())
        } else if plan.status == .confirmed {
            Button("Complete adventure") { finishing = true }.buttonStyle(GoldButton())
        } else {
            Button("Confirm outing") { Task { await store.apply(.confirm) } }.buttonStyle(GoldButton())
        }
    }

    private func editTime() {
        time = plan.meetingAt ?? .now.addingTimeInterval(3600)
        scheduling = true
    }

    private func saveTime(_ date: Date?) {
        Task { if await store.apply(.reschedule(date)) { scheduling = false } }
    }

    private func shareAgain() {
        Task { await store.sharePlan() }
    }

    private var attendance: some View {
        let confirmed = plan.status == .confirmed
        let guests = plan.replies.filter { !confirmed || $0.answer == .coming }
        return VStack(alignment: .leading, spacing: 12) {
            if confirmed {
                Text("Coming · \(guests.count)").foregroundStyle(Color.mist)
            } else {
                HStack(alignment: .top) {
                    ForEach(Reply.Answer.allCases, id: \.self) { answer in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(plan.replies.filter { $0.answer == answer }.count)").font(.title3.bold())
                            Text(answer.label).font(.caption).foregroundStyle(Color.mist)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Divider()
                if plan.previousCount > 0 { Text("\(plan.previousCount) previously responded").font(.footnote) }
                if guests.isEmpty {
                    if plan.previousCount == 0 {
                        Text("Waiting for responses").foregroundStyle(Color.mist).frame(maxWidth: .infinity)
                    }
                    Button("Share again") { shareAgain() }.buttonStyle(NeutralButton()).frame(maxWidth: 210)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(guests) { reply in
                HStack(spacing: 12) {
                    Text(String(reply.name.prefix(1))).frame(width: 32, height: 32).background(
                        Color.panel, in: Circle())
                    Text(reply.name)
                    Spacer()
                    Label(
                        reply.answer.label,
                        systemImage: reply.answer == .coming
                            ? "checkmark" : reply.answer == .declined ? "hand.thumbsdown" : "calendar.badge.minus"
                    )
                    .font(.footnote).foregroundStyle(
                        reply.answer == .coming ? Color.positive : reply.answer == .declined ? .negative : .mist)
                }.frame(minHeight: 44)
                Divider()
            }
        }
    }
}
