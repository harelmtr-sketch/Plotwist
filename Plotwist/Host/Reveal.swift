import SwiftUI

struct Reveal: View {
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var change = false

    private var page: some View {
        Page {
            heading
            content
        }
    }

    private var heading: some View {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Preferences", systemImage: "slider.horizontal.3") { store.preferences = true }
                    .labelStyle(.iconOnly).font(.title2).frame(width: 44, height: 44)
                    .disabled(store.phase != .idle)
            }
    }

    @ViewBuilder private var content: some View {
            if let error = store.error {
                Text(error).foregroundStyle(Color.mist)
                Button("Choose area") { store.preferences = true }
            }
            if store.phase != .idle {
                door
            } else if let candidate = store.journal.candidate {
                review(candidate)
            } else if let plan = store.journal.plan {
                PlanView(plan: plan)
            } else {
                door
            }
    }

    var body: some View {
        page.sensoryFeedback(trigger: store.phase) { before, after -> SensoryFeedback? in
            guard store.journal.filters.haptics else { return nil }
            if after == .finding { return .impact }
            return before == .opening && after == .idle ? .success : nil
        }
    }

    private var title: String {
        guard store.phase == .idle else { return "What’s the plan?" }
        if let candidate = store.journal.candidate { return candidate.destination.category.title }
        if let plan = store.journal.plan { return plan.status == .draft ? "Your plan" : "Your outing" }
        return "What’s the plan?"
    }

    private var door: some View {
        let filters = store.journal.filters
        let mode = filters.transport == .any ? "drive" : filters.transport.rawValue.lowercased()
        return Group {
            Button { store.preferences = true } label: {
                HStack {
                    Image(systemName: "location.fill").foregroundStyle(Color.twist)
                    Text("\(filters.area?.name ?? "Nearby") · \(filters.minutes) min \(mode)")
                    Image(systemName: "chevron.down").font(.caption.bold())
                }.foregroundStyle(Color.mist).frame(minHeight: 44)
            }.disabled(store.phase != .idle)
            Spacer(minLength: 4)
            Button { store.search(reducedMotion: reduced) } label: {
                MysteryDoor(phase: store.phase).frame(maxWidth: 314)
                    .frame(maxWidth: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Open mystery door")
            .disabled(store.phase != .idle)
            Spacer(minLength: 8)
            if store.phase == .finding {
                Button("Stop searching") { store.stopSearch() }.frame(maxWidth: .infinity)
            }
            Button(store.phase == .idle ? "Reveal a plan" : store.phase == .finding ? "Finding a place…" : "Opening…") {
                store.search(reducedMotion: reduced)
            }.buttonStyle(GoldButton()).disabled(store.phase != .idle)
        }
    }

    private func review(_ candidate: Candidate) -> some View {
        Group {
            Spacer(minLength: 4)
            CategoryArt(kind: candidate.destination.category)
            Spacer(minLength: 4)
            Venue(destination: candidate.destination, distance: candidate.distance)
            Spacer(minLength: 8)
            Button(store.journal.plan == nil ? "Let’s do it" : "Use this destination") {
                if store.journal.plan == nil { Task { await store.accept() } }
                else { change = true }
            }.buttonStyle(GoldButton())
            .confirmationDialog("Switch destinations? This removes the attached quest and asks guests to reply again.", isPresented: $change, titleVisibility: .visible) {
                Button("Change destination") { Task { await store.accept() } }
            }
            Button("Reveal another") { store.search(reducedMotion: reduced) }
                .foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 44)
            if store.journal.plan != nil {
                Button("Keep current plan") { store.journal.candidate = nil; store.error = nil }
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }.disabled(store.saving)
    }
}

struct CategoryArt: View {
    let kind: Activity.Kind
    var body: some View {
        ZStack {
            Circle().fill(Color.twist.opacity(0.08)).overlay(Circle().stroke(Color.twist.opacity(0.22)))
            Image(systemName: kind.art).resizable().scaledToFit().padding(48).foregroundStyle(Color.twist)
        }.frame(height: 210).frame(maxWidth: .infinity).accessibilityHidden(true)
    }
}
