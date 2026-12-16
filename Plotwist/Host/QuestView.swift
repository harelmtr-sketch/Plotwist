import SwiftUI

enum QuestDeck {
    static let general = [
        "Ask a regular what keeps them coming back here.",
        "Ask someone nearby where they’d go next. Get a place name.",
        "Give a stranger a genuine compliment about their style.",
        "Ask another group if you can join their table for five minutes.",
        "Learn the name of someone new here and introduce yourself.",
        "Ask a local for a hidden gem you could walk to from here.",
        "Offer to take a group photo for someone trying to fit everyone in.",
        "Ask someone how they first found this spot.",
    ]
    static let themed: [Activity.Kind: [String]] = [
        .nature: ["Ask a walker which path has the best view.", "Ask a dog owner to introduce you to their dog."],
        .food: ["Ask the next table which dish stole the show.", "Ask your server what they order on a day off."],
        .coffee: ["Ask a regular for an off-menu drink tip.", "Ask to share a table and learn one thing about your tablemate."],
        .bowling: ["Ask the next lane to name your next shot.", "Challenge a neighbor to a one-frame bowl-off."],
        .pool: ["Ask a player for one tip, then try it on the table.", "Invite a new opponent to play one rack."],
        .beach: ["Ask a nearby group if you can join their game.", "Ask a local where to catch the sunset."],
        .arcade: ["Invite a stranger to a two-player game.", "Ask a high scorer to teach you one trick."],
        .cinema: ["After the credits, trade one-word reviews with another moviegoer.", "Ask someone in line which movie deserves a sequel."],
        .market: ["Ask a vendor what sold out first last week.", "Get a stranger’s recipe for something on sale here."],
        .miniGolf: ["Ask another player to pick your putting stance.", "Challenge the next group to a one-hole playoff."],
        .museum: ["Ask a visitor which piece they’d take home.", "Ask a guide for a detail most people miss."],
        .theater: ["At intermission, trade ending predictions with another guest.", "Ask a theater regular what to see next."],
        .library: ["Ask a librarian for a book they wish more people borrowed.", "At checkout, ask a reader for a five-star book."],
    ]

    static func draw(for kind: Activity.Kind?, avoiding seen: Set<String>, partySize: Int = 1) -> String {
        let specific = kind.flatMap { themed[$0] } ?? []
        let options = specific + general
        let used = Set(seen.map { $0.components(separatedBy: " • ").last ?? $0 })
        let dare = specific.filter { !used.contains($0) }.randomElement()
            ?? general.filter { !used.contains($0) }.randomElement()
            ?? options.randomElement()!
        guard partySize > 1 else { return dare }
        let player = ["Last to arrive", "Next birthday", "Shortest commute", "Longest name"].randomElement()!
        return "\(player) • \(dare)"
    }
}

struct QuestView: View {
    let embedded: Bool
    var expand: () -> Void = {}
    @Environment(HostStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var candidate: Quest?
    @State private var shown = Set<String>()
    private enum DrawPhase { case waiting, lifting, turning, ready }
    @State private var phase = DrawPhase.ready
    private var drawing: Bool { phase == .waiting || phase == .lifting }
    @State private var abandoning = false
    private var flipping: Bool { phase == .turning && !reduced }

    var body: some View {
        Page {
            HStack {
                Text(embedded ? "Add a side quest?" : "Side quests").font(
                    embedded ? .title2.bold() : .largeTitle.bold())
                Spacer()
                if !embedded, let active = store.journal.active {
                    ShareLink(item: active.text).labelStyle(.iconOnly).foregroundStyle(.white)
                }
            }.padding(.top, embedded ? 16 : 0)
            if embedded, let plan = store.journal.plan, store.journal.standalone == nil {
                Text("For \(plan.destination.name)").foregroundStyle(Color.mist)
            }
            if let error = store.error { Text(error) }
            if embedded && (candidate == nil || drawing) && store.journal.active == nil { Spacer() }
            if let active = store.journal.active {
                if embedded { tag(active) }
                else { QuestRoom(active: active, lifting: false, draw: draw) }
                Spacer()
                activeActions(active)
            } else if let candidate, !drawing {
                tag(candidate)
                Spacer()
                HStack(spacing: 24) {
                    Button("Draw another") { draw() }
                    Button("Skip") {
                        self.candidate = nil; if embedded { dismiss() }
                    }
                }.foregroundStyle(Color.mist).frame(maxWidth: .infinity, minHeight: 44)
                Button("Accept quest") {
                    Task {
                        guard store.journal.active == nil, await store.setQuest(candidate) else { return }
                        self.candidate = nil
                        if embedded { dismiss() }
                    }
                }.buttonStyle(GoldButton())
            } else {
                if embedded {
                    Button(action: draw) {
                        KeyHat(drawing: phase == .lifting && !reduced).frame(maxWidth: 160).frame(maxWidth: .infinity)
                    }.buttonStyle(.plain).accessibilityLabel("Draw from the hat")
                } else {
                    QuestRoom(active: nil, lifting: phase == .lifting && !reduced, draw: draw)
                    if let plan = store.journal.plan {
                        Label { Text("For your \(plan.destination.category.displayName.lowercased()) outing") } icon: { Image(systemName: "key.horizontal").foregroundStyle(Color.twist) }
                            .font(.subheadline).frame(maxWidth: .infinity)
                    }
                }
                Spacer()
                Button("Draw a quest") { draw() }.buttonStyle(GoldButton()).disabled(drawing)
            }
            if embedded && (candidate == nil || drawing) {
                Button(store.journal.active == nil ? "Skip" : "Close") {
                    candidate = nil
                    if embedded { dismiss() }
                }.foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .disabled(store.saving || phase != .ready)
        .task(id: candidate?.id) { await animateDraw() }
        .onChange(of: reduced) { if reduced { phase = .ready } }
        .sensoryFeedback(.impact, trigger: drawing) { _, isDrawing in isDrawing && store.journal.filters.haptics }
        .onChange(of: store.journal.plan?.destination) {
            candidate = nil; shown = []
        }
        .onChange(of: store.journal.active?.id) { candidate = nil }
    }

    private func draw() {
        guard phase == .ready else { return }
        expand()
        let seen = shown.union(store.journal.keys.prefix(5).map(\.quest.text))
        let text = QuestDeck.draw(
            for: store.journal.plan?.destination.category, avoiding: seen,
            partySize: store.journal.plan?.partySize ?? store.journal.filters.headcount)
        shown.insert(text)
        candidate = Quest(text: text)
        phase = reduced ? .ready : .waiting
    }

    private func animateDraw() async {
        guard candidate != nil, phase == .waiting, !reduced else { phase = .ready; return }
        do {
            // Mount the hat at rest first, including when drawing again from a tag.
            try await Task.sleep(for: .milliseconds(30))
            guard phase == .waiting else { return }
            withAnimation(.easeOut(duration: 0.4)) { phase = .lifting }
            try await Task.sleep(for: .milliseconds(430))
            guard phase == .lifting else { return }
            phase = .turning
            try await Task.sleep(for: .milliseconds(100))
            guard phase == .turning else { return }
            withAnimation(.easeOut(duration: 0.25)) { phase = .ready }
        } catch { /* A new draw or dismissal cancels this sequence. */ }
    }

    private func tag(_ quest: Quest) -> some View {
        VStack(spacing: 0) {
            ZStack {
                Image("tag-cord").resizable().frame(width: 200, height: 130).offset(x: -10, y: 24)
                Image("key-a").rotationEffect(.degrees(-90)).offset(x: -26, y: -12)
            }.frame(height: 116).zIndex(1).accessibilityHidden(true)
            PaperTag(text: quest.text, mystery: flipping)
                .frame(maxWidth: 302)
                .rotation3DEffect(.degrees(flipping ? 80 : 0), axis: (0, 1, 0))
        }.frame(maxWidth: .infinity)
    }

    @ViewBuilder private func activeActions(_ quest: Quest) -> some View {
        if !embedded && store.journal.standalone == nil {
            Button { store.tab = .reveal } label: {
                HStack(spacing: 8) { Text("View outing"); Image(systemName: "chevron.right").font(.caption) }
            }.frame(maxWidth: .infinity, minHeight: 44)
        }
        Button("Abandon quest") { abandoning = true }.foregroundStyle(Color.negative)
            .frame(maxWidth: .infinity, minHeight: 44)
            .confirmationDialog("Abandon this quest?", isPresented: $abandoning, titleVisibility: .visible) {
                Button("Abandon quest", role: .destructive) {
                    Task { if await store.setQuest(nil), embedded { dismiss() } }
                }
            }
        if embedded && store.journal.standalone != nil {
            Button("Attach to outing") {
                Task {
                    if await store.apply(.quest(quest)) { store.journal.standalone = nil; dismiss() }
                }
            }.buttonStyle(GoldButton())
        } else {
            Button("Complete quest") {
                var done = quest
                done.completed = true
                Task { if await store.setQuest(done), embedded { dismiss() } }
            }.buttonStyle(GoldButton())
        }

    }
}

struct CollectionView: View {
    let keys: [Souvenir]
    var body: some View {
        List(keys) { item in
            NavigationLink {
                Page {
                    Text(item.quest.text).font(.title.bold())
                    if let venue = item.venue { Text(venue) }
                    Text(item.date, style: .date)
                }
            } label: {
                Label {
                    Text(item.quest.text).lineLimit(2)
                    Text(item.date, style: .date).foregroundStyle(Color.mist)
                } icon: {
                    Image("key-a").resizable().frame(width: 16, height: 40)
                }
            }
        }.listStyle(.plain).navigationTitle("Collected keys").scrollContentBackground(.hidden).background(Color.canvas)
    }
}
