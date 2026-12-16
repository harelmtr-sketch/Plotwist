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
    @State private var settled = false

    var body: some View {
        Group {
            if showDetails {
                details
            } else {
                overview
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
                    Text(quest.displayText)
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

    @ViewBuilder private var overview: some View {
        let roster = VoteRoster(plan: plan, headcount: store.journal.filters.headcount)
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 8) {
                Spacer(minLength: 4)
                if plan.status == .confirmed {
                    Label("Locked in", systemImage: "lock.fill")
                        .foregroundStyle(Color.twist).font(.subheadline.weight(.semibold))
                }
                MysteryDoor(room: true, revealed: true, category: plan.destination.category)
                    .frame(width: 180, height: 279)
                    .background { DoorLight(phase: .opening) }
                Text(plan.destination.name)
                    .font(.title3.bold()).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
            }.frame(maxWidth: .infinity)
            Button { showDetails = true } label: {
                Image(systemName: "ellipsis.circle").font(.title2)
                    .foregroundStyle(Color.twist).frame(width: 44, height: 44).contentShape(Rectangle())
            }.accessibilityLabel("Outing details")
        }
        Spacer(minLength: 4)
        if store.offline {
            Button("Offline · Retry sync") { Task { await store.refresh() } }
        }
        VStack(alignment: .leading, spacing: 0) {
            Text("\(roster.coming) of \(roster.total) in").font(.headline)
                .padding(.bottom, 8)
            ForEach(roster.seats.indices, id: \.self) { index in
                voteRow(roster.seats[index])
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .font(.subheadline)
            }
            if store.saving { ProgressView().frame(maxWidth: .infinity) }
            primaryAction.padding(.top, 14)
        }
        .padding(16)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 24))
        .offset(y: settled || reduced ? 0 : 16)
        .opacity(settled ? 1 : 0)
        .onAppear {
            withAnimation(reduced ? .linear(duration: 0.12) : .spring(duration: 0.42, bounce: 0.04)) {
                settled = true
            }
        }
    }

    @ViewBuilder private func voteRow(_ seat: VoteRoster.Seat) -> some View {
        switch seat {
        case .host(let answer): vote("You (Host)", answer)
        case .guest(let reply): vote(reply.name, reply.answer)
        case .open:
            HStack {
                Text("Open spot")
                Spacer()
                Circle().strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(width: 18, height: 18).accessibilityHidden(true)
            }.foregroundStyle(Color.mist)
        }
    }

    private func vote(_ name: String, _ answer: Reply.Answer) -> some View {
        let status: ParticipantStatus = switch answer {
        case .coming: .ready
        case .declined: .dislike
        case .unavailable: .unavailable
        }
        return HStack(spacing: 8) {
            Text(name)
            Spacer(minLength: 4)
            Text(answer.label).foregroundStyle(Color.mist).layoutPriority(1)
            ParticipantStatusBadge(status: status)
        }.accessibilityElement(children: .combine)
    }

    @ViewBuilder private var details: some View {
        HStack(spacing: 8) {
            Button("Close details", systemImage: "chevron.left") { showDetails = false }
                .labelStyle(.iconOnly).frame(width: 44, height: 44)
            Text(plan.status == .draft ? "Your plan" : "Your outing").font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if plan.status != .draft {
                Button("Share again", systemImage: "square.and.arrow.up") { shareAgain() }
                    .labelStyle(.iconOnly).frame(width: 44, height: 44)
            }
            Button("Change plan", systemImage: "ellipsis.circle") { changes = true }
                .labelStyle(.iconOnly).frame(width: 44, height: 44)
        }.font(.title2).foregroundStyle(Color.twist)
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
                ).foregroundStyle(Color.twist)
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
                    Label(plan.timeLabel, systemImage: "clock").foregroundStyle(Color.twist)
                    Spacer()
                    Text(plan.meetingAt == nil ? "Set a time" : "Edit")
                    Image(systemName: "chevron.right").foregroundStyle(Color.mist)
                }.frame(minHeight: 44)
            }
            Divider()
        } else if plan.previousCount > 0 {
            Text("\(plan.previousCount) previously responded").font(.footnote).foregroundStyle(Color.mist)
        }
        if let quest = plan.quest {
            Button { store.tab = .quests } label: {
                Label(quest.displayText, systemImage: quest.completed ? "checkmark.circle" : "key.horizontal")
                    .multilineTextAlignment(.leading).frame(minHeight: 44)
            }
        }
        if plan.status == .draft {
            Text(InvitationService.local ? "Local test link · Only available on this Mac." : "Anyone with the link can view and respond.")
                .font(.footnote).foregroundStyle(Color.mist)
        }
    }

    @ViewBuilder private var primaryAction: some View {
        if plan.status == .draft {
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
}
