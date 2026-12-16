import SwiftUI

struct Journey: View {
    @Environment(HostStore.self) private var store
    var body: some View {
        Page {
            Text("Your adventures").font(.largeTitle.bold())
            if store.journal.history.isEmpty {
                Spacer()
                MysteryDoor().frame(width: 145).frame(maxWidth: .infinity)
                Text("Your adventures will appear here.").foregroundStyle(Color.mist).frame(maxWidth: .infinity)
                Spacer()
                Button("Reveal a plan") { store.tab = .reveal }.buttonStyle(GoldButton())
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(store.journal.history) { plan in
                        NavigationLink { Adventure(plan: plan) } label: {
                            HStack(spacing: 16) {
                                MysteryDoor().frame(width: 70)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(plan.destination.name).font(.headline)
                                    Text(plan.destination.category.title).foregroundStyle(Color.mist)
                                    if let date = plan.completedAt { Text(date, style: .date).font(.subheadline) }
                                    if plan.quest?.completed == true {
                                        Label("Quest completed", systemImage: "key.fill").font(.caption).foregroundStyle(Color.twist)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Color.mist)
                            }
                            .foregroundStyle(.white).multilineTextAlignment(.leading).padding(.vertical, 8)
                        }
                        if plan.id != store.journal.history.last?.id {
                            Rectangle().fill(Color.edge).frame(width: 2, height: 36)
                                .padding(.leading, 34).frame(maxWidth: .infinity, alignment: .leading)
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
            CategoryArt(kind: plan.destination.category)
            Venue(destination: plan.destination)
            if let date = plan.completedAt { Text("Completed \(date.formatted())") }
            if plan.meetingAt != nil { Text(plan.timeLabel) }
            if let quest = plan.quest {
                Label(quest.completed ? "Quest completed" : "Quest unfinished", systemImage: "key.fill").foregroundStyle(Color.twist)
                Text(quest.text)
            }
            if let error = store.error { Text(error) }
            Spacer()
            Button("Delete adventure", role: .destructive) { removing = true }
                .confirmationDialog("Delete this outing, invitation and replies?", isPresented: $removing, titleVisibility: .visible) {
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
