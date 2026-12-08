import SwiftUI

struct HomeView: View {
    @State private var session = SessionStore()
    @State private var showingGroup = false
    @State private var showingPreferences = false

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 24) {
                            VStack(spacing: 8) {
                                Text("Three spins. One adventure.")
                                    .font(.largeTitle.bold())
                                    .accessibilityAddTraits(.isHeader)

                                Text("Let the wheel pick what to do.")
                                    .font(.body)
                                    .foregroundStyle(.secondary)
                            }
                            .multilineTextAlignment(.center)

                            WheelView(session: session, sheetIsPresented: showingGroup || showingPreferences)
                                .frame(maxWidth: 360)

                            VStack(spacing: 8) {
                                HStack(spacing: 8) {
                                    ForEach(0..<SessionStore.spinLimit, id: \.self) { index in
                                        Circle()
                                            .fill(Color.primary.opacity(index < session.remaining ? 1 : 0.2))
                                            .frame(width: 8, height: 8)
                                    }
                                }
                                .accessibilityHidden(true)

                                Text(session.remaining == 1 ? "1 spin remaining" : "\(session.remaining) spins remaining")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            if !session.participants.isEmpty {
                                groupStatus
                            }

                            if (session.phase == .revealed || session.phase == .committed),
                               let index = session.selection {
                                DestinationView(activity: Activity.wheel[index], session: session)
                                    .id("destination")
                            }
                        }
                        .padding(24)
                        .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                    }
                    .onChange(of: session.phase) { _, phase in
                        if phase == .revealed {
                            proxy.scrollTo("destination", anchor: .bottom)
                        }
                    }
                }
            }
            .background(Color(uiColor: .systemBackground))
            .navigationTitle("plotwist.")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Group", systemImage: "person.2") { showingGroup = true }
                        .disabled(session.phase == .spinning)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Preferences", systemImage: "slider.horizontal.3") { showingPreferences = true }
                        .disabled(session.phase == .spinning)
                }
            }
            .sheet(isPresented: $showingGroup) { GroupSheet(session: session) }
            .sheet(isPresented: $showingPreferences) { PreferencesSheet(session: session) }
            .onChange(of: session.phase) { _, phase in
                if phase == .revealed, let index = session.selection {
                    let activity = Activity.wheel[index]
                    AccessibilityNotification.Announcement(
                        "Sample destination. \(activity.sampleDestination). \(session.remaining) spins remaining."
                    ).post()
                }
            }
        }
    }

    private var groupStatus: some View {
        VStack(spacing: 12) {
            Text(session.participants.allSatisfy(\.ready) ? "Everyone is ready" : "Waiting for everyone to be ready")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            ViewThatFits {
                HStack(spacing: 20) { participantBadges }
                VStack(spacing: 12) { participantBadges }
            }

            if let you = session.participants.first {
                Button(you.ready ? "Iג€™m not ready" : "Iג€™m ready", systemImage: "hand.thumbsup") {
                    session.toggleReadiness(you.id)
                }
                .buttonStyle(.glass)
                .frame(minHeight: 44)
                .disabled(session.phase == .spinning)
            }
        }
    }

    private var participantBadges: some View {
        ForEach(session.participants) { participant in
            Label(participant.name, systemImage: participant.ready ? "hand.thumbsup.fill" : participant.symbol)
                .font(.subheadline)
                .accessibilityLabel("\(participant.name), \(participant.ready ? "ready" : "waiting")")
        }
    }
}
