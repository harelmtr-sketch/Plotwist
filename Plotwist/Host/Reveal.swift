import SwiftUI

struct Reveal: View {
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        Group {
            if store.phase == .idle, store.journal.candidate == nil, let plan = store.journal.plan {
                Page {
                    if let error = store.error { Text(error).foregroundStyle(Color.mist) }
                    PlanView(plan: plan)
                }
            } else {
                doorway
            }
        }
        .sensoryFeedback(trigger: store.phase) { before, after -> SensoryFeedback? in
            guard store.journal.filters.haptics else { return nil }
            if after == .finding { return .impact(weight: .light) }
            return after == .idle && before != .idle && store.journal.candidate != nil && store.error == nil ? .success : nil
        }
    }

    private var doorway: some View {
        @Bindable var store = store
        return GeometryReader { box in
            let width = min(252, box.size.width * 0.7, box.size.height * 0.39)
            ZStack(alignment: .top) {
                Color.canvas.ignoresSafeArea()
                DoorScene(width: width)
                    .padding(.top, 71)
                VStack(spacing: 8) {
                    Spacer()
                    if store.completedNotice {
                        Button("Adventure added to History. View history") {
                            store.tab = .history; store.completedNotice = false
                        }.font(.subheadline)
                    }
                    if let error = store.error, store.phase == .idle {
                        Text(error).foregroundStyle(Color.mist).font(.subheadline)
                        if store.needsLocation {
                            Link("Open Settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                        }
                    }
                    if (store.phase == .idle && store.journal.candidate == nil) || store.phase == .finding {
                        Button {
                            if store.phase == .finding { store.stopSearch() }
                            else if store.needsLocation { store.quickPanel = true }
                            else { store.search(reducedMotion: reduced) }
                        } label: {
                            HStack(spacing: 8) {
                                if store.phase == .finding { ProgressView().tint(Color.canvas) }
                                Text(actionTitle)
                            }
                        }.buttonStyle(GoldButton())
                            .accessibilityHint(store.phase == .finding ? "Tap to stop searching" : "")
                    }
                }.padding(.horizontal, 20).padding(.bottom, 16)
                if store.quickPanel {
                    Color.black.opacity(0.5).ignoresSafeArea()
                        .onTapGesture { store.quickPanel = false }
                        .accessibilityLabel("Close preferences")
                }
                VStack(spacing: 6) {
                    summary
                    if store.quickPanel { QuickPanel(filters: $store.journal.filters) }
                }.padding(.horizontal, 20)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: store.quickPanel) { _, showing in
            showing && store.journal.filters.haptics
        }
    }

    private var summary: some View {
        let f = store.journal.filters
        let budget = f.budget == .any ? "Any budget" : "Prefer " + f.budget.rawValue.lowercased()
        let size = f.headcount == 1 ? "1 person" : "\(f.headcount) people"
        return HStack(spacing: 0) {
            Button("Settings", systemImage: "slider.horizontal.3") {
                store.quickPanel = false
                store.preferences = true
            }.labelStyle(.iconOnly).frame(width: 44, height: 44)
            Button { store.quickPanel.toggle() } label: {
                HStack(spacing: 8) {
                    Text("\(f.area?.name ?? "Nearby") · \(f.minutes) min · \(budget) · \(size)")
                        .font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.85)
                    Image(systemName: store.quickPanel ? "chevron.up" : "chevron.down").font(.caption.bold())
                }.frame(minHeight: 44).contentShape(Rectangle())
            }
        }
        .foregroundStyle(store.quickPanel ? Color.twist : .white)
        .buttonStyle(LocationButton())
        .allowsHitTesting(store.phase == .idle && store.journal.candidate == nil)
        .accessibilityHidden(store.phase != .idle || store.journal.candidate != nil)
    }

    private var actionTitle: String {
        if store.phase == .finding { return "Finding a place…" }
        if store.needsLocation { return "Choose area" }
        return store.error == nil ? "Reveal a plan" : "Try again"
    }
}

private struct DoorScene: View {
    let width: CGFloat
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scene
    private var revealed: Bool { store.phase == .idle && store.journal.candidate != nil }
    private var beams: Bool { !reduced && (store.phase == .opening || store.phase == .popping) }
    private var light: String {
        if revealed { return "behind-sheet" }
        if beams { return "open" }
        return store.phase == .finding ? "searching" : "idle"
    }

    var body: some View {
        let k = width / 240
        let sway = store.phase == .idle && !revealed && store.tab == .reveal && !store.quickPanel && !store.preferences && scene == .active && !reduced
        Button { store.search(reducedMotion: reduced) } label: {
            MysteryDoor(phase: store.phase, idleSway: sway, room: true, revealed: revealed)
                .frame(width: width, height: 372 * k)
                .background(alignment: .top) {
                    ZStack {
                        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !sway)) { tick in
                            let cycle = sin(tick.date.timeIntervalSinceReferenceDate * .pi / 2)
                            Image("door-room-light-" + light).resizable()
                                .opacity(sway ? 0.92 + 0.08 * cycle : 1)
                        }
                        if beams { Image("door-beams").resizable().transition(.opacity) }
                    }
                    .frame(width: 480 * k, height: 760 * k).offset(y: -90 * k)
                    .animation(reduced ? nil : .easeInOut(duration: 0.55), value: beams)
                    .allowsHitTesting(false)
                }
                .overlay {
                    if store.phase == .popping, !reduced, let candidate = store.journal.candidate {
                        ZStack {
                            Ellipse().fill(.black.opacity(0.6)).frame(width: 170, height: 22).blur(radius: 10).offset(y: 144)
                            CategoryPanel(kind: candidate.destination.category, cropped: false)
                                .frame(width: 150, height: 244).clipShape(.rect(cornerRadius: 16))
                                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.canvas, lineWidth: 5))
                                .rotationEffect(.degrees(-4)).shadow(color: .black.opacity(0.6), radius: 22, y: 24)
                        }.scaleEffect(width / 252).offset(y: 108 * k)
                            .transition(.scale(scale: 0.35, anchor: .top).combined(with: .opacity))
                    }
                }
                .animation(reduced ? nil : .spring(duration: 0.28, bounce: 0.22), value: store.phase == .popping)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel("Open mystery door")
        .allowsHitTesting(store.phase == .idle && !revealed && !store.quickPanel)
        .accessibilityHidden(store.phase != .idle || revealed || store.quickPanel)
    }
}

struct CategoryArt: View {
    let kind: Activity.Kind
    var width: CGFloat = 190
    var body: some View {
        MysteryDoor(category: kind).frame(width: width).frame(maxWidth: .infinity)
    }
}
