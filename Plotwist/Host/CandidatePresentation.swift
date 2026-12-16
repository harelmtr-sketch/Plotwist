import SwiftUI

struct CandidatePresentation: View {
    let door: Anchor<CGRect>?
    private let artHeight: CGFloat = 168
    private let topInset: CGFloat = 22
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var change = false
    @State private var invite = false
    @GestureState private var drag: CGFloat = 0

    private var visible: Bool {
        store.tab == .reveal && store.phase == .idle && store.journal.candidate != nil
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if store.tab == .reveal, store.phase != .finding, let candidate = store.journal.candidate {
                Color.black.opacity(visible ? 0.60 : 0).ignoresSafeArea()
                    .onTapGesture { store.dismissCandidate() }.transition(.opacity)
                GeometryReader { box in
                    let height = min(box.size.height, 518)
                    let travel = visible ? 0 : height + box.safeAreaInsets.bottom
                    let origin = door.map { box[$0] } ?? .zero
                    let panelCenter = box.size.height - height + topInset + artHeight / 2
                    ScrollView {
                        details(candidate, origin: origin, panelCenter: panelCenter + travel)
                            .frame(minHeight: height, alignment: .top)
                    }
                    .scrollClipDisabled()
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: height)
                    .background(alignment: .top) {
                        UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28)
                            .fill(Color.panel)
                            .overlay(alignment: .top) {
                                Capsule().fill(.white.opacity(0.25)).frame(width: 36, height: 5).padding(.top, 6)
                            }
                    }
                    // Let the artwork extend above the rising sheet, then clip scrolling content.
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28).inset(by: -travel))
                    .background(alignment: .bottom) { Color.panel.frame(height: 64).offset(y: 63) }
                    .offset(y: travel + (reduced ? 0 : drag))
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 12)
                            .updating($drag) { value, state, _ in
                                if value.startLocation.y < 190 { state = max(0, value.translation.height) }
                            }
                            .onEnded { value in
                                if value.startLocation.y < 190 && value.predictedEndTranslation.height > 105 {
                                    store.dismissCandidate()
                                }
                            })
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .allowsHitTesting(visible)
                .accessibilityHidden(!visible)
                .transition(.asymmetric(insertion: .opacity, removal: reduced ? .opacity : .move(edge: .bottom)))
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape) { store.dismissCandidate() }
            }
        }
        .animation(reduced ? .linear(duration: 0.1) : .spring(duration: visible ? 0.38 : 0.22, bounce: 0), value: visible)
    }

    // Keep the same artwork in the scroll view throughout. While the sheet
    // is below the screen, lift just this card into the doorway.
    private func artwork(_ kind: Activity.Kind, origin: CGRect, panelCenter: CGFloat) -> some View {
        let width = origin.width
        let starting = store.phase == .opening
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return CategoryGlyph(kind: kind)
            .padding(visible ? 8 : width * 0.07)
            .frame(width: visible ? nil : width * 0.84, height: visible ? artHeight : width * 0.96)
            .background(Color.canvas, in: shape)
            .overlay { shape.strokeBorder(Color.twist.opacity(visible ? 0 : 0.26), lineWidth: 1) }
            .compositingGroup()
            .shadow(color: .black.opacity(visible ? 0 : 0.65), radius: 14, y: 14)
            .scaleEffect(starting ? 0.86 : 1)
            .opacity(starting ? 0 : 1)
            .offset(y: starting ? 14 : 0)
            .animation(reduced ? nil : .spring(duration: HostStore.RevealTiming.pull, bounce: 0), value: starting)
            .offset(y: visible ? 0 : origin.midY + width * 0.32 - panelCenter)
    }

    private func details(_ candidate: Candidate, origin: CGRect, panelCenter: CGFloat) -> some View {
        let place = candidate.destination
        let distance = Measurement(value: candidate.distance, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road))
        return VStack(alignment: .leading, spacing: 0) {
            artwork(place.category, origin: origin, panelCenter: panelCenter)
                .frame(maxWidth: .infinity).frame(height: artHeight)
                .overlay(alignment: .topTrailing) {
                    Button { store.dismissCandidate() } label: {
                        Image(systemName: "xmark").font(.subheadline.bold()).foregroundStyle(Color.twist)
                            .frame(width: 30, height: 30).background(Color.canvas.opacity(0.78), in: Circle())
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }.accessibilityLabel("Close").padding(3)
                }
            Text(place.name).font(.title2.bold()).padding(.top, 16)
            Text("\(place.category.displayName) · \(distance) away").foregroundStyle(Color.mist).padding(.top, 4)
            if place.address != place.name { Text(place.address).foregroundStyle(Color.mist) }
            Button {
                place.place.getDirections(by: store.journal.filters.transport)
            } label: {
                HStack(spacing: 8) { Text("Directions"); Image(systemName: "arrow.up.right") }
            }.frame(minHeight: 44)
            if let error = store.error { Text(error).foregroundStyle(Color.negative).font(.footnote) }
            Spacer(minLength: 12)
            HStack(spacing: 12) {
                Button(store.journal.plan == nil ? "Let’s do it" : "Use this destination") {
                    if store.journal.plan == nil { Task { await store.accept() } } else { change = true }
                }.buttonStyle(GoldButton())
                    .confirmationDialog("Switch destinations? This removes the attached quest and asks guests to reply again.", isPresented: $change, titleVisibility: .visible) {
                        Button("Change destination") { Task { await store.accept() } }
                    }
                Button { invite = true } label: {
                    Image(systemName: "square.and.arrow.up").font(.title2)
                        .frame(width: 54, height: 54).background(Color.raised, in: Circle())
                }.foregroundStyle(Color.twist).accessibilityLabel("Share plan")
                    .confirmationDialog(
                        store.journal.plan == nil ? "Accept this place and create an invite link?"
                            : "Change destination and share? This removes the quest and asks guests to reply again.",
                        isPresented: $invite, titleVisibility: .visible
                    ) {
                        Button(store.journal.plan == nil ? "Accept and share" : "Change and share") {
                            Task {
                                await store.accept()
                                await store.sharePlan()
                            }
                        }
                    }
            }
            Button("Reveal another") { store.search(reducedMotion: reduced) }
                .buttonStyle(NeutralButton()).padding(.top, 12)
        }
        .padding(.horizontal, 20).padding(.top, topInset)
        .disabled(store.saving)
    }
}
