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
        return ZStack(alignment: .top) {
            Color.canvas.ignoresSafeArea()
            VStack(spacing: 0) {
                summary.hidden().accessibilityHidden(true)
                GeometryReader { space in
                    let width = min(252, space.size.width * 0.7, space.size.height * 0.57)
                    DoorScene(width: width)
                        .position(x: space.size.width / 2, y: space.size.height / 2)
                }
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
                let actionable = (store.phase == .idle && store.journal.candidate == nil) || store.phase == .finding
                Button {
                    if store.phase == .finding { store.stopSearch() }
                    else if store.needsLocation { store.quickPanel = true }
                    else { store.search(reducedMotion: reduced) }
                } label: {
                    HStack(spacing: 8) {
                        if store.phase == .finding { ProgressView().tint(Color.canvas) }
                        Text(actionTitle)
                    }
                }.buttonStyle(GoldButton(compact: true))
                    .accessibilityHint(store.phase == .finding ? "Tap to stop searching" : "")
                .opacity(actionable ? 1 : 0)
                .allowsHitTesting(actionable)
                .accessibilityHidden(!actionable)
            }.padding(.horizontal, 20).padding(.bottom, 34)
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
        .foregroundStyle(Color.twist)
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

struct DoorLight: View {
    let phase: HostStore.Phase
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var settings: (intensity: Double, spread: CGFloat) {
        switch phase {
        case .idle: (0.085, 1.06)
        case .finding: (0.14, 1.22)
        case .opening, .popping: (0.20, 1.42)
        }
    }

    var body: some View {
        GeometryReader { box in
            let w = box.size.width
            let h = box.size.height
            // Match the 208 pt opening and the sill on the 240 × 372 artboard.
            let sill = h * 350 / 372
            let reach = h * 0.48
            ZStack {
                LinearGradient(colors: [.floorLight, .floorLight.opacity(0.45), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(width: w * 1.6, height: reach)
                    .mask {
                        Path { path in
                            let edge = w * (0.8 - settings.spread / 2)
                            path.addLines([
                                CGPoint(x: w * 0.37, y: 0), CGPoint(x: w * 1.23, y: 0),
                                CGPoint(x: w * 1.6 - edge, y: reach), CGPoint(x: edge, y: reach),
                            ])
                            path.closeSubpath()
                        }
                    }
                    .blur(radius: w * 0.025)
                    .position(x: w / 2, y: sill + reach / 2)
                Ellipse()
                    .fill(.ellipticalGradient(colors: [.floorLight, .clear]))
                    .frame(width: w * 1.18, height: h * 0.17)
                    .position(x: w / 2, y: sill)
                    .blur(radius: 6)
            }
            .opacity(settings.intensity)
            .blendMode(.screen)
            .compositingGroup()
        }
        .animation(reduced ? nil : .easeOut(duration: 0.50), value: phase)
        .allowsHitTesting(false)
    }
}

private struct DoorScene: View {
    let width: CGFloat
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scene
    private var revealed: Bool { store.phase == .idle && store.journal.candidate != nil }
    var body: some View {
        let k = width / 240
        let sway = store.phase == .idle && !revealed && store.tab == .reveal && !store.quickPanel && !store.preferences && scene == .active && !reduced
        Button { store.search(reducedMotion: reduced) } label: {
            MysteryDoor(
                phase: store.phase, idleSway: sway, revealed: revealed,
                category: store.phase == .popping || revealed ? store.journal.candidate?.destination.category : nil)
                .frame(width: width, height: 372 * k)
                .background {
                    DoorLight(phase: revealed ? .opening : store.phase)
                }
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
        MysteryDoor(category: kind).frame(width: width)
            .background { DoorLight(phase: .opening) }
            .frame(maxWidth: .infinity)
    }
}
