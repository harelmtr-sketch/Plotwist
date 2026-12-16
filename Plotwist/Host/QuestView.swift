import SwiftUI

enum QuestDeck {
    static let general = [
        "meet someone new", "ask a local where to go next", "compliment a stranger",
        "ask to join another table", "learn a regular’s name", "offer to take a group photo",
    ]
    static let themed: [Activity.Kind: [String]] = [
        .nature: ["ask a walker for a scenic route", "meet a dog and its owner"],
        .food: ["ask the next table what to order", "get the server’s favorite dish"],
        .coffee: ["get a regular’s drink tip", "ask to share a café table"],
        .bowling: ["let the next lane call a shot", "challenge a neighbor to one frame"],
        .pool: ["try another player’s trick", "invite a stranger to play a rack"],
        .beach: ["ask to join a beach game", "ask a local for a sunset spot"],
        .arcade: ["challenge a stranger to a game", "learn a trick from a high scorer"],
        .cinema: ["swap reviews after the credits", "ask a moviegoer for a film tip"],
        .market: ["ask a vendor what sold out first", "get a recipe from a shopper"],
        .miniGolf: ["let a stranger pick a stance", "challenge the next group to one hole"],
        .museum: ["ask a visitor to pick a favorite", "ask a guide for a hidden detail"],
        .theater: ["swap predictions at intermission", "ask a regular what to see next"],
        .library: ["ask a librarian for a hidden gem", "get a book tip from a reader"],
    ]

    static func draw(for kind: Activity.Kind, avoiding seen: Set<String>) -> String {
        let options = themed[kind] ?? []
        func prompt(_ action: String) -> String { "One person has to " + action + "." }
        let fresh = options.map(prompt).filter { !seen.contains($0) }
        return fresh.randomElement() ?? general.map(prompt).filter { !seen.contains($0) }.randomElement()
            ?? prompt((options + general).randomElement()!)
    }
}

struct QuestView: View {
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var pulling = false
    @State private var abandoning = false

    var body: some View {
        Page {
            Text("Quests").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            if let error = store.error { Text(error).foregroundStyle(Color.negative) }
            if let quest = store.journal.active {
                note(quest)
                HStack {
                    Button("Abandon quest", role: .destructive) { abandoning = true }
                        .confirmationDialog("Abandon this quest?", isPresented: $abandoning) {
                            Button("Abandon quest", role: .destructive) { Task { await store.setQuest(nil) } }
                        }
                    Spacer()
                    ShareLink(item: quest.displayText).labelStyle(.iconOnly)
                }.frame(minHeight: 44)
                Button("Complete quest") {
                    var done = quest
                    done.completed = true
                    Task { await store.setQuest(done) }
                }.buttonStyle(GoldButton())
            } else {
                if store.journal.keys.isEmpty { Spacer(minLength: 24) }
                hat
                if store.journal.keys.isEmpty { Spacer(minLength: 24) }
            }
            ForEach(store.journal.keys) { item in
                note(item.quest, venue: item.venue, date: item.date)
            }
        }
        .disabled(store.saving || pulling)
        .sensoryFeedback(.impact(weight: .light), trigger: pulling) { _, value in
            value && store.journal.filters.haptics
        }
    }

    private var hat: some View {
        let enabled = store.journal.canDrawQuest
        return VStack(spacing: 8) {
            Button {
                guard enabled, !pulling, let plan = store.journal.plan else { return }
                pulling = true
                Task {
                    defer { pulling = false }
                    if !reduced { try? await Task.sleep(for: .milliseconds(400)) }
                    guard store.journal.plan?.id == plan.id, store.journal.canDrawQuest else { return }
                    let seen = Set(store.journal.keys.prefix(5).map(\.quest.displayText))
                    let text = QuestDeck.draw(for: plan.destination.category, avoiding: seen)
                    await store.setQuest(Quest(text: text))
                }
            } label: {
                VStack(spacing: 8) {
                    KeyHat(pulling: pulling && !reduced).frame(width: 156)
                        .animation(reduced ? nil : .easeOut(duration: 0.35), value: pulling)
                    if enabled { Text("Draw a quest").font(.subheadline.weight(.medium)) }
                }.contentShape(Rectangle())
            }
            .accessibilityLabel("Draw a quest")
            .disabled(!enabled)
            .opacity(enabled ? 1 : 0.45)
            if !enabled {
                Text("Lock in an outing to draw a quest.").foregroundStyle(Color.mist).font(.subheadline)
            }
        }.frame(maxWidth: .infinity)
    }

    private func note(_ quest: Quest, venue: String? = nil, date: Date? = nil) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "key.horizontal").font(.title2)
                Spacer()
                if quest.completed { Label("Completed", systemImage: "checkmark").font(.caption) }
            }
            Text(quest.displayText).font(.title3.weight(.semibold))
            if let venue { Text(venue).font(.subheadline) }
            if let date { Text(date, style: .date).font(.caption) }
        }
        .foregroundStyle(Color.canvas)
        .padding(20)
        .background(Color.paper, in: RoundedRectangle(cornerRadius: 8))
        .padding(.top, 8)
    }
}
