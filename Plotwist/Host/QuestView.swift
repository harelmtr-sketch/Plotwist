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
        VStack(alignment: .leading, spacing: 12) {
            Text("Quests").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            if let error = store.error { Text(error).foregroundStyle(Color.negative) }
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    Cords().stroke(Color.mist, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    Pin(size: 16)
                }
                .frame(height: 42)
                .accessibilityHidden(true)
                board
            }
            .disabled(store.saving || pulling)
        }
        .frame(maxWidth: 520)
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.canvas.ignoresSafeArea())
        .sensoryFeedback(.impact(weight: .light), trigger: pulling) { _, value in
            value && store.journal.filters.haptics
        }
    }

    private var board: some View {
        VStack(spacing: 0) {
            hat.padding(.horizontal, 16).padding(.top, 20).padding(.bottom, 6)
            ScrollView {
                VStack(spacing: 16) {
                    if let quest = store.journal.active {
                        VStack(spacing: 8) {
                            note(quest, category: store.journal.plan?.destination.category)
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
                        }
                    }
                    ForEach(store.journal.keys) { item in
                        note(item.quest, category: item.category, venue: item.venue, date: item.date)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 18)
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: .infinity)
        }
        .padding(4)
        .background { Pegboard() }
    }

    private var hat: some View {
        let enabled = store.journal.canDrawQuest
        return HStack(spacing: 14) {
            Button(action: draw) {
                KeyHat(pulling: pulling && !reduced).frame(width: 92)
                    .animation(reduced ? nil : .easeOut(duration: 0.35), value: pulling)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Draw a quest")
            .accessibilityHidden(enabled)
            .disabled(!enabled)
            .opacity(enabled ? 1 : 0.78)
            .background {
                Ellipse().fill(Color.paper.opacity(0.12)).blur(radius: 16)
            }
            if enabled {
                Button("Draw a quest", action: draw).buttonStyle(GoldButton(compact: true))
            } else {
                Text(store.journal.active == nil ? "Lock in an outing to draw a quest." : "Finish or abandon this quest to draw another.")
                    .font(.subheadline).foregroundStyle(Color.mist)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func draw() {
        guard store.journal.canDrawQuest, !pulling, let plan = store.journal.plan else { return }
        pulling = true
        Task {
            defer { pulling = false }
            if !reduced { try? await Task.sleep(for: .milliseconds(400)) }
            guard store.journal.plan?.id == plan.id, store.journal.canDrawQuest else { return }
            let seen = Set(store.journal.keys.prefix(5).map(\.quest.displayText))
            let text = QuestDeck.draw(for: plan.destination.category, avoiding: seen)
            await store.setQuest(Quest(text: text))
        }
    }

    private func note(_ quest: Quest, category: Activity.Kind?, venue: String? = nil, date: Date? = nil) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "key.horizontal").font(.headline)
                    .foregroundStyle(category?.artColor ?? .paper)
                    .padding(6).background(Color.canvas, in: Circle())
                Spacer()
                if quest.completed { Label("Completed", systemImage: "checkmark").font(.caption) }
            }
            Text(quest.displayText).font(.title3.weight(.semibold))
            if let venue { Text(venue).font(.subheadline) }
            if let date { Text(date, style: .date).font(.caption) }
        }
        .foregroundStyle(Color.canvas)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.paper)
                .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
        }
        .overlay(alignment: .top) { Pin(size: 12).offset(y: -5) }
    }
}

private struct Pin: View {
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(.radialGradient(colors: [.paper, .twist, .twist.opacity(0.8)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.7))
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.5), radius: 1.5, y: 1.5)
            .accessibilityHidden(true)
    }
}

private struct Cords: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for x in [rect.width * 0.2, rect.width * 0.8] {
            path.move(to: CGPoint(x: rect.midX, y: 8))
            path.addLine(to: CGPoint(x: x, y: rect.maxY + 4))
        }
        return path
    }
}

private struct Pegboard: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14)
        shape
            .fill(.linearGradient(colors: [.raised, .panel], startPoint: .top, endPoint: .bottom))
            .overlay {
                Canvas { context, size in
                    let step: CGFloat = 16
                    var holes = Path()
                    for x in stride(from: step, to: size.width - 4, by: step) {
                        for y in stride(from: step, to: size.height - 4, by: step) {
                            holes.addEllipse(in: CGRect(x: x - 1.25, y: y - 1.25, width: 2.5, height: 2.5))
                        }
                    }
                    context.fill(holes.offsetBy(dx: 0, dy: 0.75), with: .color(.white.opacity(0.06)))
                    context.fill(holes, with: .color(.black.opacity(0.55)))
                }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(.linearGradient(colors: [.twist, .twist.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 4)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10).strokeBorder(.black.opacity(0.35), lineWidth: 1).padding(4)
            }
            .shadow(color: .black.opacity(0.55), radius: 18, y: 10)
            .accessibilityHidden(true)
    }
}
