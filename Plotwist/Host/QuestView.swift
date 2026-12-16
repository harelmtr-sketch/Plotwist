import SwiftUI

enum QuestDeck {
    static let general = [
        "Give this outing a movie title. Everyone pitches one, then pick a winner.",
        "Tell a tiny story and let the others guess the ending.",
        "Invent a secret handshake that takes exactly three moves.",
        "Choose a theme song for today. Hum just enough for the others to guess it.",
        "Describe your week in three words. Let your friends fill in the gaps.",
        "Take turns adding one sentence to a very unlikely origin story.",
        "Find three things around you that share a color.",
        "Make up a holiday together. Decide what everyone eats on it.",
        "Each pick a superpower that would only be useful today.",
        "Name a place you would all visit if you could teleport for an hour.",
        "Give everyone a role on an imaginary film crew.",
        "Describe a favorite movie badly and see who guesses first.",
    ]
    static let themed: [Activity.Kind: [String]] = [
        .nature: [
            "Pick a tree and give it a backstory.", "Listen quietly for ten seconds. Compare the sounds you caught.",
        ],
        .food: ["Invent a dish named after your group.", "Describe a favorite meal without naming any ingredients."],
        .coffee: ["Give each drink a ridiculous movie title.", "Design a dream café together. Start with its name."],
        .bowling: ["Everyone invent a tiny victory dance.", "Pick a new team name for every frame."],
        .pool: ["Narrate one shot like a sports commentator.", "Give each ball a nickname based on its color."],
        .beach: ["Find a cloud that looks like an animal.", "Make up a name for the color of the water."],
        .arcade: [
            "Find a game nobody has tried and invent its rules.",
            "Choose a three-letter team name for the high score board.",
        ],
        .cinema: ["Pitch a sequel in exactly one sentence.", "Cast your friends in an imaginary trailer."],
    ]

    static func draw(for kind: Activity.Kind?, avoiding seen: Set<String>) -> String {
        let specific = kind.flatMap { themed[$0] } ?? []
        return specific.filter { !seen.contains($0) }.randomElement()
            ?? general.filter { !seen.contains($0) }.randomElement()
            ?? general.randomElement()!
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
        let text = QuestDeck.draw(for: store.journal.plan?.destination.category, avoiding: seen)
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
