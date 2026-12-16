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
                summary.opacity(store.phase == .idle && store.journal.candidate != nil ? 0 : 1)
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

/// The source follows the widening gap, while the far edge fans out on the floor.
private struct FloorSpill: Shape {
    var opening: CGFloat

    var animatableData: CGFloat {
        get { opening }
        set { opening = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = rect.midX + rect.width * 0.245 * (1 - opening)
        let source = rect.width * (0.022 + 0.247 * opening)
        let base = rect.width * (0.25 + 0.19 * opening)
        var path = Path()
        path.addLines([
            CGPoint(x: center - source, y: rect.minY), CGPoint(x: center + source, y: rect.minY),
            CGPoint(x: center + base, y: rect.maxY), CGPoint(x: center - base, y: rect.maxY)
        ])
        path.closeSubpath()
        return path
    }
}

struct DoorLight: View {
    let phase: HostStore.Phase
    var idle = 0.105
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var settings: (intensity: Double, spread: CGFloat) {
        switch phase {
        case .idle: (idle, 1.06)
        case .finding: (0.14, 1.22)
        case .opening, .pullingCard: (0.20, 1.42)
        }
    }

    var body: some View {
        GeometryReader { box in
            let w = box.size.width
            let h = box.size.height
            // Match the 208 pt opening and the sill on the 240 × 372 artboard.
            let sill = h * 350 / 372
            let reach = h * 0.61
            let ajar = phase == .idle || phase == .finding
            ZStack {
                LinearGradient(colors: [.floorLight, .floorLight.opacity(0.45), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(width: w * 1.6, height: reach)
                    .mask { FloorSpill(opening: ajar ? 0 : 1) }
                    .blur(radius: w * 0.012)
                    .position(x: w / 2, y: sill + reach / 2)
                Ellipse()
                    .fill(.ellipticalGradient(colors: [.floorLight, .clear]))
                    .frame(width: w * settings.spread * 0.8, height: h * 0.17)
                    .position(x: w / 2, y: sill)
                    .opacity(ajar ? 0.25 : 1)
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
    @State private var since = Date()
    private var revealed: Bool { store.phase == .idle && store.journal.candidate != nil }
    var body: some View {
        let k = width / 240
        let sway = store.phase == .idle && !revealed && store.tab == .reveal && !store.quickPanel && !store.preferences && scene == .active && !reduced
        Button { store.search(reducedMotion: reduced) } label: {
            TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !sway)) { tick in
                let wave = sway ? sin(tick.date.timeIntervalSince(since) * .pi / 2) : 0
                MysteryDoor(phase: store.phase, angle: 12 + 2.5 * wave, revealed: revealed && !reduced)
                    .frame(width: width, height: 372 * k)
                    .background {
                        DoorLight(phase: revealed ? .opening : store.phase, idle: 0.105 + 0.04 * wave)
                    }
            }
            .animation(reduced ? nil : .easeOut(duration: 0.3), value: sway)
            .onChange(of: sway) { _, on in if on { since = .now } }
            .overlay {
                if store.phase == .pullingCard, let candidate = store.journal.candidate {
                    RevealCard(kind: candidate.destination.category, width: width)
                        .transition(reduced ? .opacity : .asymmetric(
                            insertion: .scale(scale: 0.86).combined(with: .offset(y: 14)).combined(with: .opacity),
                            removal: .opacity))
                }
            }
            .animation(reduced ? .linear(duration: 0.12) : .spring(duration: 0.38, bounce: 0),
                       value: store.phase == .pullingCard)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel("Open mystery door")
        .allowsHitTesting(store.phase == .idle && !revealed && !store.quickPanel)
        .accessibilityHidden(store.phase != .idle || revealed || store.quickPanel)
    }
}

private struct RevealCard: View {
    let kind: Activity.Kind
    let width: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: width * 0.07, style: .continuous)
        CategoryGlyph(kind: kind)
            .padding(width * 0.07)
            .frame(width: width * 0.84, height: width * 0.96)
            .background(Color.canvas, in: shape)
            .overlay { shape.strokeBorder(Color.twist.opacity(0.26), lineWidth: 1) }
            .compositingGroup()
            .shadow(color: .black.opacity(0.65), radius: 14, y: 14)
            .offset(y: width * 0.32)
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
