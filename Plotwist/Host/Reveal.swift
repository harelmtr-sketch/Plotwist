import SwiftUI

struct Reveal: View {
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var change = false

    private var page: some View {
        Page {
            if store.journal.plan == nil || store.phase != .idle || store.journal.candidate != nil { heading }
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
        if let error = store.error, store.journal.candidate != nil || store.journal.plan != nil {
            Text(error).foregroundStyle(Color.mist)
            if store.journal.plan == nil { Button("Choose area") { store.preferences = true } }
        }
        if store.phase == .idle, let candidate = store.journal.candidate {
            review(candidate)
        } else if store.phase == .idle, let plan = store.journal.plan {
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
        return "What’s the plan?"
    }

    private var actionTitle: String {
        if store.needsLocation { return "Choose area" }
        switch store.phase {
        case .idle: return store.error == nil ? "Reveal a plan" : "Try again"
        case .finding: return "Finding a place…"
        case .opening: return "Opening…"
        }
    }

    private var door: some View {
        let filters = store.journal.filters
        let mode = filters.transport == .any ? "drive" : filters.transport.rawValue.lowercased()
        return Group {
            Button {
                store.preferences = true
            } label: {
                HStack {
                    Text("\(filters.area?.name ?? "Nearby") · \(filters.minutes) min \(mode)")
                    Image(systemName: "chevron.right").font(.caption.bold())
                }.foregroundStyle(Color.mist).frame(minHeight: 44)
            }.disabled(store.phase != .idle)
            Spacer(minLength: 4)
            Button {
                store.search(reducedMotion: reduced)
            } label: {
                MysteryDoor(phase: store.phase).frame(maxWidth: 228)
                    .frame(maxWidth: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Open mystery door")
            .allowsHitTesting(store.phase == .idle)
            Spacer(minLength: 8)
            if store.completedNotice {
                HStack {
                    Text("Adventure added to History.").font(.subheadline)
                    Spacer()
                    Button("View history") {
                        store.tab = .history; store.completedNotice = false
                    }
                }
            }
            if let error = store.error, store.journal.candidate == nil, store.journal.plan == nil {
                Text(error).font(.subheadline).foregroundStyle(Color.mist).frame(maxWidth: .infinity)
                if store.needsLocation {
                    Link("Open Settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            Button("Stop searching") { store.stopSearch() }
                .frame(maxWidth: .infinity, minHeight: 44)
                .opacity(store.phase == .finding ? 1 : 0)
                .disabled(store.phase != .finding)
                .accessibilityHidden(store.phase != .finding)
            Button(actionTitle) {
                if store.needsLocation { store.preferences = true } else { store.search(reducedMotion: reduced) }
            }.buttonStyle(GoldButton()).disabled(store.phase != .idle)
        }
    }

    private func review(_ candidate: Candidate) -> some View {
        Group {
            CategoryArt(kind: candidate.destination.category)
            Venue(destination: candidate.destination, distance: candidate.distance)
            Spacer(minLength: 8)
            Button(store.journal.plan == nil ? "Let’s do it" : "Use this destination") {
                if store.journal.plan == nil { Task { await store.accept() } } else { change = true }
            }.buttonStyle(GoldButton())
                .confirmationDialog(
                    "Switch destinations? This removes the attached quest and asks guests to reply again.",
                    isPresented: $change, titleVisibility: .visible
                ) {
                    Button("Change destination") { Task { await store.accept() } }
                }
            Button("Reveal another") { store.search(reducedMotion: reduced) }
                .buttonStyle(NeutralButton())
            if store.journal.plan != nil {
                Button("Keep current plan") {
                    store.journal.candidate = nil; store.error = nil
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
        }.disabled(store.saving)
    }
}

struct CategoryArt: View {
    let kind: Activity.Kind
    var width: CGFloat = 190
    var body: some View {
        MysteryDoor(category: kind).frame(width: width).frame(maxWidth: .infinity)
    }
}
