import SwiftUI

struct Journey: View {
    @Environment(HostStore.self) private var store
    var body: some View {
        Page {
            Text("Your adventures").font(.largeTitle.bold())
            if store.journal.history.isEmpty {
                Spacer()
                Image("history-door-closed").resizable().frame(width: 56, height: 80).frame(maxWidth: .infinity)
                Text("Your adventures will appear here.").foregroundStyle(Color.mist).frame(maxWidth: .infinity)
                Spacer()
                Button("Reveal a plan") { store.tab = .reveal }.buttonStyle(GoldButton())
            } else {
                if store.journal.plan == nil {
                    Button {
                        store.tab = .reveal
                    } label: {
                        HStack(spacing: 16) {
                            Image("history-door-closed").renderingMode(.template)
                            Text("Reveal a plan").font(.headline)
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.frame(minHeight: 64)
                    }
                }
                LazyVStack(spacing: 0) {
                    ForEach(store.journal.history) { plan in
                        NavigationLink {
                            Adventure(plan: plan)
                        } label: {
                            HStack(spacing: 16) {
                                Image("history-door-open").frame(width: 28)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(plan.destination.category.title + " " + plan.destination.name).font(.headline)
                                    if let date = plan.completedAt {
                                        Text(date, style: .date).font(.subheadline).foregroundStyle(Color.mist)
                                    }
                                    if plan.quest?.completed == true {
                                        Label("Quest completed", systemImage: "key.horizontal").font(.caption)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Color.mist)
                            }
                            .foregroundStyle(.white).multilineTextAlignment(.leading).padding(.vertical, 8)
                        }
                        if plan.id != store.journal.history.last?.id {
                            Rectangle().fill(Color.edge).frame(width: 2, height: 36)
                                .padding(.leading, 14).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        }
    }
}

private struct Adventure: View {
    let plan: Outing
    @Environment(HostStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var removing = false

    var body: some View {
        Page {
            Text(plan.destination.category.title).font(.largeTitle.bold())
            CategoryArt(kind: plan.destination.category, width: 150)
            Venue(destination: plan.destination)
            if let size = plan.partyLabel { Text(size) }
            if let date = plan.completedAt { Text("Completed \(date.formatted())") }
            if plan.meetingAt != nil { Text(plan.timeLabel) }
            if let quest = plan.quest {
                Label(quest.completed ? "Quest completed" : "Quest unfinished", systemImage: "key.fill")
                    .foregroundStyle(Color.twist)
                Text(quest.displayText)
            }
            if let error = store.error { Text(error) }
            Spacer()
            Button("Delete from history", role: .destructive) { removing = true }
                .confirmationDialog(
                    "Delete this outing, invitation and replies?", isPresented: $removing, titleVisibility: .visible
                ) {
                    Button("Delete", role: .destructive) {
                        Task {
                            await store.delete(plan)
                            if !store.journal.history.contains(where: { $0.id == plan.id }) { dismiss() }
                        }
                    }
                }
        }
    }
}
