import SwiftUI
import UIKit

struct WheelView: View {
    let session: SessionStore
    let sheetIsPresented: Bool
    let showDestination: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @GestureState private var dragIsActive = false
    @State private var dragAngle: Double?
    @State private var dragTime: Date?
    @State private var dragVelocity = 0.0
    @State private var angle = 0.0
    @State private var pointerTilt = 0.0
    @State private var hubPressed = false

    private struct MotionState: Equatable {
        let phase: SessionStore.Phase
        let inactive: Bool
        let reduceMotion: Bool
        let dragging: Bool
    }

    private var motion: MotionState {
        MotionState(
            phase: session.phase,
            inactive: scenePhase != .active || sheetIsPresented,
            reduceMotion: reduceMotion,
            dragging: dragIsActive
        )
    }

    private var highlightedIndex: Int? {
        session.phase == .revealed || session.phase == .committed || session.phase == .ended
            ? session.selection : nil
    }

    var body: some View {
        GeometryReader { geometry in
            let diameter = geometry.size.width
            let hubDiameter = max(44, min(80, diameter * 0.28))

            ZStack(alignment: .top) {
                WheelDisc(activities: Activity.wheel, unavailable: session.unavailable,
                          highlightedIndex: highlightedIndex, rotation: angle)
                    .rotationEffect(.degrees(angle))
                    .contentShape(Circle())
                    .gesture(rimDrag(diameter: diameter, hubDiameter: hubDiameter))
                    .overlay {
                        Circle()
                            .fill(.white)
                            .frame(width: hubDiameter, height: hubDiameter)
                            .overlay {
                                Button {
                                    if highlightedIndex != nil { showDestination() }
                                    else { Task { await session.beginSpin() } }
                                } label: {
                                    hubLabel
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        .padding(4)
                                }
                                .buttonStyle(.plain)
                                .accessibilityValue(availability)
                                .contentShape(Circle())
                                .disabled(!session.canSpin && highlightedIndex == nil)
                            }
                            .scaleEffect(hubPressed ? 0.92 : 1)
                    }

                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(.black)
                    .rotationEffect(.degrees(pointerTilt), anchor: .top)
                    .padding(.top, -8)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .coordinateSpace(.named("wheel"))
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(.top, 8)
        .task(id: motion) { await runMotion() }
        .onChange(of: dragIsActive) { _, active in
            if !active {
                dragAngle = nil
                dragTime = nil
                dragVelocity = 0
            }
        }
    }

    @ViewBuilder private var hubLabel: some View {
        if session.phase == .searching {
            ProgressView().accessibilityLabel("Finding nearby places")
        } else if session.phase == .spinning {
            Image(systemName: "arrow.trianglehead.clockwise")
                .font(AppTheme.font(.title3, weight: .semibold))
                .symbolEffect(.rotate, options: .repeating, isActive: !reduceMotion)
                .accessibilityLabel("Spinning")
        } else if let highlightedIndex {
            Text(Activity.wheel[highlightedIndex].name)
                .font(AppTheme.font(.caption, weight: .semibold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .accessibilityHint("Opens the destination")
        } else if session.canSpin {
            Text("Spin")
                .font(AppTheme.font(.headline, weight: .semibold))
                .accessibilityLabel("Spin the activity wheel")
        } else {
            VStack(spacing: 3) {
                Image(systemName: "lock.fill").accessibilityHidden(true)
                Text("Waiting")
            }
            .font(AppTheme.font(.caption, weight: .semibold))
            .foregroundStyle(AppTheme.secondary)
        }
    }

    private var availability: String {
        guard session.selection != nil || !session.unavailable.isEmpty else { return "" }
        let names = Activity.wheel.enumerated().compactMap { index, activity in
            session.unavailable.contains(index) ? nil : activity.name
        }
        return names.isEmpty ? "No activities available" : "Available: \(names.formatted(.list(type: .and)))"
    }

    private var canDrag: Bool {
        !reduceMotion && session.canSpin && session.phase == .ready
    }

    private func rimDrag(diameter: Double, hubDiameter: Double) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named("wheel"))
            .updating($dragIsActive) { _, state, _ in
                if canDrag { state = true }
            }
            .onChanged { value in
                guard canDrag else { return }
                // The gesture is attached to the stationary wheel container.
                let center = CGPoint(x: diameter / 2, y: diameter / 2)
                let startRadius = hypot(value.startLocation.x - center.x, value.startLocation.y - center.y)
                guard startRadius > hubDiameter / 2 + 8, startRadius <= diameter / 2 else { return }
                let next = atan2(value.location.y - center.y, value.location.x - center.x) * 180 / .pi
                if let dragAngle, let dragTime {
                    let difference = (next - dragAngle + 540).truncatingRemainder(dividingBy: 360) - 180
                    angle += difference
                    let elapsed = value.time.timeIntervalSince(dragTime)
                    if elapsed > 0 {
                        dragVelocity = 0.5 * dragVelocity + 0.5 * difference / elapsed
                    }
                }
                dragAngle = next
                dragTime = value.time
            }
            .onEnded { value in
                guard canDrag, let dragTime, value.time.timeIntervalSince(dragTime) < 0.12,
                      abs(dragVelocity) >= 110 else { return }
                let direction = dragVelocity < 0 ? -1.0 : 1.0
                Task { await session.beginSpin(direction: direction) }
            }
    }

    private func runMotion() async {
        let state = motion
        if state.phase == .spinning, let selected = session.selection {
            await spin(to: selected, state: state)
            return
        }
        guard !state.inactive, !state.reduceMotion, !state.dragging,
              state.phase == .ready || state.phase == .assembling else { return }
        let initialAngle = angle
        let start = ContinuousClock.now
        while !Task.isCancelled {
            let time = seconds(since: start)
            angle = initialAngle + sin(time * .pi / 3) * 2
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    private func spin(to index: Int, state: MotionState) async {
        let count = Activity.wheel.count
        let direction = session.spinDirection
        let initialAngle = angle
        let target = WheelGeometry.landingAngle(from: angle, index: index, count: count, direction: direction)
        if state.inactive || state.reduceMotion {
            hubPressed = false
            pointerTilt = 0
            angle = target.truncatingRemainder(dividingBy: 360)
            if !state.inactive {
                try? await Task.sleep(for: .milliseconds(180))
            }
            if !Task.isCancelled { session.finishSpin() }
            return
        }

        withAnimation(.easeOut(duration: 0.15)) { hubPressed = true }
        try? await Task.sleep(for: .milliseconds(150))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.15)) { hubPressed = false }

        let feedback = UISelectionFeedbackGenerator()
        let impact = UIImpactFeedbackGenerator(style: .medium)
        if session.haptics {
            feedback.prepare()
            impact.prepare()
        }
        let start = ContinuousClock.now
        var lastTick = start - .milliseconds(100)
        var previous = WheelGeometry.selectedIndex(at: angle, count: count)
        while !Task.isCancelled {
            let progress = min(seconds(since: start) / 4.5, 1)
            let eased = 1 - pow(1 - progress, 5) * (1 + 5 * progress)
            angle = initialAngle + (target - initialAngle) * eased
            let current = WheelGeometry.selectedIndex(at: angle, count: count)
            if current != previous {
                pointerTilt = 13 * direction
                withAnimation(.spring(response: 0.22, dampingFraction: 0.58)) { pointerTilt = 0 }
                if session.haptics && seconds(since: lastTick) >= 0.1 {
                    feedback.selectionChanged()
                    lastTick = .now
                }
                previous = current
            }
            if progress == 1 {
                angle = angle.truncatingRemainder(dividingBy: 360)
                if session.haptics { impact.impactOccurred() }
                session.finishSpin()
                return
            }
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    private func seconds(since start: ContinuousClock.Instant) -> Double {
        let components = start.duration(to: .now).components
        return Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
}
