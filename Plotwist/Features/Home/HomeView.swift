import SwiftUI
import UIKit

struct HomeView: View {
    private enum Sheet: Identifiable {
        case calendar, invitation, preferences, destination

        var id: String {
            switch self {
            case .calendar: "calendar"
            case .invitation: "invitation"
            case .preferences: "preferences"
            case .destination: "destination"
            }
        }
    }

    @State private var session = SessionStore()
    @State private var date = Date.now
    @State private var sheet: Sheet?
    @ScaledMetric(relativeTo: .title3) private var dateSize = 20.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    var body: some View {
        NavigationStack {
            GeometryReader { viewport in
                ScrollView {
                    VStack(spacing: 0) {
                        Spacer(minLength: 12)
                        centerpiece(diameter: min(360, max(220, viewport.size.height - 196)))
                        Spacer(minLength: 24)
                        footer
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity, minHeight: viewport.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background { AppBackground() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.white, for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Calendar", systemImage: "calendar") { sheet = .calendar }
                        .disabled(session.busy)
                }
                ToolbarItem(placement: .principal) {
                    Text(date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                        .font(.system(size: dateSize, weight: .medium, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .accessibilityAddTraits(.isHeader)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Preferences", systemImage: "slider.horizontal.3") { sheet = .preferences }
                        .disabled(session.busy)
                }
            }
            .sheet(item: $sheet) { active in
                switch active {
                case .calendar:
                    CalendarSheet(date: $date)
                case .invitation:
                    GroupSheet(session: session)
                case .preferences:
                    PreferencesSheet(session: session)
                case .destination:
                    DestinationSheet(session: session)
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                        .presentationBackgroundInteraction(.disabled)
                }
            }
            #if DEBUG
            .task {
                session.seedDebugCrew(ProcessInfo.processInfo.environment["PlotwistDebugCrew"]
                    ?? UserDefaults.standard.string(forKey: "PlotwistDebugCrew"))
            }
            #endif
            .onChange(of: session.phase) { _, phase in
                if phase == .revealed {
                    sheet = .destination
                }
            }
        }
    }

    private func centerpiece(diameter: CGFloat) -> some View {
        ZStack {
            VStack(spacing: 16) {
                WheelView(session: session, sheetIsPresented: sheet != nil || !isToday) {
                    sheet = .destination
                }
                .frame(maxWidth: diameter)

                HStack(spacing: 9) {
                    ForEach(0..<SessionStore.spinLimit, id: \.self) { index in
                        Circle()
                            .fill(index < session.remaining ? AppTheme.ink : AppTheme.neutral)
                            .frame(width: 8, height: 8)
                    }
                }
                .accessibilityHidden(true)

                Text(session.remaining == 1 ? "1 spin left" : "\(session.remaining) spins left")
                    .font(AppTheme.font(.subheadline))
                    .foregroundStyle(AppTheme.secondary)
                if let message = session.searchMessage {
                    Text(message)
                        .font(AppTheme.font(.subheadline))
                        .multilineTextAlignment(.center)
                }
                if session.usingDemoLocation { LocationNotice() }
                #if DEBUG
                if let origin = session.origin {
                    Text(origin.label)
                        .font(AppTheme.font(.caption))
                        .foregroundStyle(AppTheme.secondary)
                }
                #endif
            }
            .opacity(isToday ? 1 : 0)
            .allowsHitTesting(isToday)
            .accessibilityHidden(!isToday)

            if !isToday {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Sample past adventure")
                        .font(AppTheme.font(.subheadline))
                        .foregroundStyle(AppTheme.secondary)
                    DestinationSummary.historical(on: date)
                }
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !isToday {
                Button("Back to today", systemImage: "calendar") { date = .now }
                    .buttonStyle(PrimaryButtonStyle())
            } else if let host = session.participants.first {
                Text("\(session.readyCount)/\(session.participants.count) ready")
                    .font(AppTheme.font(.subheadline, weight: .semibold))
                ParticipantRow(participants: session.participants, invite: { sheet = .invitation })
                    .disabled(session.busy)
                Button(host.ready ? "Ready" : "I'm ready",
                       systemImage: host.ready ? "checkmark" : "hand.thumbsup") {
                    session.toggleReadiness(host.id)
                    if session.haptics { UISelectionFeedbackGenerator().selectionChanged() }
                }
                .buttonStyle(PrimaryButtonStyle(
                    fill: host.ready ? AppTheme.softGreen : AppTheme.ink,
                    foreground: host.ready ? AppTheme.green : .white
                ))
                .animation(reduceMotion ? .easeOut(duration: 0.15) : AppTheme.spring, value: host.ready)
                .disabled(!session.canManageRoster)
                .accessibilityAddTraits(host.ready ? .isSelected : [])
            } else {
                HStack {
                    Text("Solo")
                        .font(AppTheme.font(.subheadline, weight: .semibold))
                    Spacer()
                    Button {
                        sheet = .invitation
                    } label: {
                        Image(systemName: "person.badge.plus").frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Invite friends")
                    .disabled(session.busy)
                }
            }
        }
    }
}
