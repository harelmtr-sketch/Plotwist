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
    @State private var drawing = false
    @State private var abandoning = false
    @State private var flipping = false

    var body: some View {
        Page {
            HStack {
                Text(embedded ? "Add a side quest?" : "Side quests").font(
                    embedded ? .title2.bold() : .largeTitle.bold())
                Spacer()
                if !embedded, let active = store.journal.active {
                    ShareLink(item: active.text).labelStyle(.iconOnly)
                }
            }.padding(.top, embedded ? 16 : 0)
            if !embedded && store.journal.plan == nil && store.journal.active == nil && candidate == nil {
                Text("Add a little twist to your hangout.").foregroundStyle(Color.mist)
            }
            if let plan = store.journal.plan, store.journal.standalone == nil {
                Text("For \(plan.destination.name)").foregroundStyle(Color.mist)
            }
            if let error = store.error { Text(error) }
            if (candidate == nil || drawing) && store.journal.active == nil { Spacer() }
            if let active = store.journal.active {
                tag(active)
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
                Button {
                    draw()
                } label: {
                    KeyHat(drawing: drawing && !reduced).frame(maxWidth: embedded ? 160 : 264).frame(
                        maxWidth: .infinity)
                }.buttonStyle(.plain).accessibilityLabel("Draw from the hat")
                Spacer()
                Button("Draw a quest") { draw() }.buttonStyle(GoldButton()).disabled(drawing)
            }
            if embedded && candidate == nil {
                Button(store.journal.active == nil ? "Skip" : "Close") {
                    candidate = nil
                    if embedded { dismiss() }
                }.foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 44)
            }
            if !embedded && !store.journal.keys.isEmpty && candidate == nil && store.journal.active == nil {
                NavigationLink {
                    CollectionView(keys: store.journal.keys)
                } label: {
                    Label("Collected keys", systemImage: "key.fill").frame(maxWidth: .infinity, minHeight: 44)
                }
            }
        }
        .disabled(store.saving)
        .sensoryFeedback(.impact, trigger: drawing) { _, isDrawing in isDrawing && store.journal.filters.haptics }
        .onChange(of: store.journal.plan?.destination) {
            candidate = nil; shown = []
        }
        .onChange(of: store.journal.active?.id) { candidate = nil }
    }

    private func draw() {
        guard !drawing else { return }
        expand()
        let seen = shown.union(store.journal.keys.prefix(5).map(\.quest.text))
        let text = QuestDeck.draw(for: store.journal.plan?.destination.category, avoiding: seen)
        shown.insert(text)
        candidate = Quest(text: text)
        withAnimation(reduced ? nil : .easeOut(duration: 0.4)) { drawing = true }
        Task {
            try? await Task.sleep(for: .milliseconds(reduced ? 80 : 450))
            flipping = !reduced
            drawing = false
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.easeOut(duration: 0.25)) { flipping = false }
        }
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
            Button("View outing") { store.tab = .reveal }.frame(maxWidth: .infinity, minHeight: 44)
            Spacer()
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

private struct CollectionView: View {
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
