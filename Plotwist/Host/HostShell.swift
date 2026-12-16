import SwiftUI

struct HostShell: View {
    @State private var store = HostStore()
    @State private var questSize = PresentationDetent.medium
    @Environment(\.scenePhase) private var scene

    var body: some View {
        navigation
            .background(Color.canvas.ignoresSafeArea())
            .overlay(alignment: .bottom) { CandidatePresentation() }
            .sheet(isPresented: $store.preferences) { FilterSheet(filters: store.journal.filters) }
            .sheet(isPresented: $store.questSheet) {
                NavigationStack { QuestView(embedded: true, expand: { questSize = .large }) }
                    .presentationDetents([.medium, .large], selection: $questSize).presentationDragIndicator(.visible)
                    .onAppear { questSize = store.journal.active == nil ? .medium : .large }
            }
            .sheet(isPresented: $store.sharing) {
                if let url = store.link, let plan = store.journal.plan {
                    SharePanel(
                        text: "\(plan.destination.category.title) \(plan.destination.name) · \(plan.timeLabel)",
                        url: url)
                }
            }
            .task(id: scene) {
                guard scene == .active else {
                    if scene == .background { store.stopSearch() }
                    return
                }
                while !Task.isCancelled {
                    await store.refresh()
                    try? await Task.sleep(for: .seconds(4))
                }
            }
            .onChange(of: store.tab) {
                store.quickPanel = false; store.stopSearch(); store.error = nil; store.needsLocation = false
            }
            .environment(store)
            .tint(.twist)
            .preferredColorScheme(.dark)
    }

    @ViewBuilder private var navigation: some View {
        if #available(iOS 26.0, *) {
            SystemHostTabs(selection: $store.tab, destination: destination)
        } else {
            fallback
        }
    }

    private func destination(_ tab: HostStore.Tab) -> some View {
        NavigationStack {
            switch tab {
            case .history: Journey()
            case .reveal: Reveal()
            case .quests: QuestView(embedded: false)
            }
        }
    }

    private var fallback: some View {
        GeometryReader { box in
            VStack(spacing: 0) {
                ZStack {
                    Color.canvas.ignoresSafeArea()
                    ForEach(HostStore.Tab.allCases, id: \.self) { tab in
                        destination(tab)
                            .opacity(store.tab == tab ? 1 : 0)
                            .allowsHitTesting(store.tab == tab)
                            .accessibilityHidden(store.tab != tab)
                    }
                }
                HostTabs(selection: $store.tab)
                    .opacity(store.quickPanel ? 0.5 : 1)
                    .overlay { if store.quickPanel { Color.clear.contentShape(Rectangle()).onTapGesture { store.quickPanel = false } } }
                    .padding(.bottom, -max(0, box.safeAreaInsets.bottom - 21))
            }
        }
    }
}

private extension HostStore.Tab {
    var icon: String {
        switch self {
        case .history: "clock.arrow.circlepath"
        case .reveal: "door.left.hand.closed"
        case .quests: "key.horizontal"
        }
    }
}

@available(iOS 26.0, *)
private struct SystemHostTabs<Destination: View>: View {
    @Binding var selection: HostStore.Tab
    let destination: (HostStore.Tab) -> Destination
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var taps: [HostStore.Tab: Int] = [:]

    var body: some View {
        let userSelection = Binding(
            get: { selection },
            set: { tab in
                taps[tab, default: 0] += 1
                selection = tab
            })
        TabView(selection: userSelection) {
            ForEach(HostStore.Tab.allCases, id: \.self) { tab in
                Tab(value: tab) {
                    destination(tab)
                } label: {
                    Label {
                        Text(tab.rawValue)
                    } icon: {
                        Image(systemName: tab.icon)
                            .symbolEffect(.bounce, value: reduced ? 0 : taps[tab, default: 0])
                    }
                }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: taps) { _, _ in
            store.journal.filters.haptics
        }
    }
}

private struct HostTabs: View {
    @Binding var selection: HostStore.Tab
    private let glass = true
    @Namespace private var capsule
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var taps: [HostStore.Tab: Int] = [:]

    @ViewBuilder var body: some View {
        if glass {
            tabs.padding(4)
                .background(.ultraThinMaterial, in: Capsule())
                .background(Color.panel.opacity(0.52), in: Capsule())
                .overlay(Capsule().fill(.linearGradient(colors: [.white.opacity(0.11), .white.opacity(0.02), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom)).allowsHitTesting(false))
                .overlay(Capsule().stroke(.linearGradient(colors: [.white.opacity(0.4), .white.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: 0.7))
                .shadow(color: .black.opacity(0.5), radius: 15, y: 10)
                .padding(.horizontal, 20)
        } else {
            tabs.padding(.top, 4).overlay(alignment: .top) { Divider() }
        }
    }
    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(HostStore.Tab.allCases, id: \.self) { tab in
                Button {
                    taps[tab, default: 0] += 1
                    selection = tab
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.title2)
                            .symbolEffect(.bounce, value: reduced ? 0 : taps[tab, default: 0])
                        Text(tab.rawValue).font(.caption.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(selection == tab ? Color.twist : .white)
                    .background {
                        if glass && selection == tab {
                            Capsule().fill(.linearGradient(colors: [.white.opacity(0.19), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom))
                                .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 0.5))
                                .matchedGeometryEffect(id: "selected", in: capsule)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .sensoryFeedback(.impact(weight: .light), trigger: taps[tab, default: 0]) { _, _ in
                    store.journal.filters.haptics
                }
                .accessibilityLabel(tab.rawValue)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }.animation(reduced ? nil : .easeInOut(duration: 0.18), value: selection)
    }
}

private struct SharePanel: UIViewControllerRepresentable {
    let text: String
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [text, url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

extension Activity.Kind {
    var title: String {
        switch self {
        case .coffee: "Get coffee."
        case .bowling: "Go bowling."
        case .nature: "Explore a park."
        case .food: "Grab a bite."
        case .cinema: "Catch a movie."
        case .pool: "Play pool."
        case .beach: "Head to the beach."
        case .arcade: "Hit the arcade."
        case .market: "Explore a market."
        case .miniGolf: "Play mini golf."
        case .museum: "Visit a museum."
        case .theater: "See a show."
        case .library: "Browse a library."
        }
    }

    var art: String {
        switch self {
        case .coffee: "cup.and.saucer.fill"
        case .bowling: "figure.bowling"
        case .nature: "tree.fill"
        case .food: "fork.knife"
        case .cinema: "popcorn.fill"
        case .pool: "circle.grid.3x3.fill"
        case .beach: "beach.umbrella.fill"
        case .arcade: "gamecontroller.fill"
        case .market: "basket.fill"
        case .miniGolf: "figure.golf"
        case .museum: "building.columns.fill"
        case .theater: "theatermasks.fill"
        case .library: "books.vertical.fill"
        }
    }
}

extension Outing {
    var timeLabel: String {
        guard let meetingAt else { return "Time TBD" }
        var format = Date.FormatStyle(date: .abbreviated, time: .shortened).timeZone(.specificName(.short))
        format.timeZone = zone
        return meetingAt.formatted(format)
    }
}

struct Venue: View {
    let destination: Destination
    var distance: Double?
    @Environment(HostStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(destination.name).font(.title2.bold())
            if let distance {
                Text(
                    "\(Measurement(value: distance, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road))) away"
                )
                .foregroundStyle(Color.mist)
            }
            if destination.address != destination.name {
                Text(destination.address).foregroundStyle(Color.mist).font(.subheadline)
            }
            Button {
                destination.place.getDirections(by: store.journal.filters.transport)
            } label: {
                HStack(spacing: 8) {
                    Text("Directions"); Image(systemName: "arrow.up.right")
                }
            }.frame(minHeight: 44)
        }
    }
}
