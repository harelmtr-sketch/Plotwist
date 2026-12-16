import SwiftUI

/// The supplied 240 × 372 image has an inset 208 × 338 yellow opening.
struct CategoryPanel: View {
    let kind: Activity.Kind
    let cropped: Bool

    var body: some View {
        GeometryReader { box in
            // The bowling frame uses y=186...326. Leave more headroom for taller silhouettes.
            let top: CGFloat = cropped ? ([.bowling, .cinema, .food].contains(kind) ? 186 : 118) : 12
            let bottom: CGFloat = cropped ? (kind == .pool ? 346 : 326) : 350
            let scale = box.size.height / (bottom - top)
            ZStack {
                Color.twist
                if let image = kind.illustration {
                    Image(uiImage: image).resizable()
                        .frame(width: 240 * scale, height: 372 * scale)
                        .position(x: box.size.width / 2, y: (186 - top) * scale)
                } else {
                    Image(systemName: kind.art).resizable().scaledToFit()
                        .foregroundStyle(Color.canvas).padding(26)
                }
            }.clipped()
        }.accessibilityHidden(true)
    }
}

struct CandidatePresentation: View {
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var change = false
    @State private var invite = false
    @State private var showingHat = false
    @GestureState private var drag: CGFloat = 0

    private var visible: Bool {
        store.tab == .reveal && store.phase == .idle && store.journal.candidate != nil
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if visible, let candidate = store.journal.candidate {
                Color.black.opacity(0.42).ignoresSafeArea()
                    .onTapGesture { store.dismissCandidate() }.transition(.opacity)
                GeometryReader { box in
                    let height = min(box.size.height, 518)
                    ScrollView {
                        details(candidate).frame(minHeight: height, alignment: .top)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: height)
                    .background(Color.panel.ignoresSafeArea(edges: .bottom))
                    .clipShape(.rect(topLeadingRadius: 28, topTrailingRadius: 28))
                    .background(alignment: .bottom) { Color.panel.frame(height: 64).offset(y: 63) }
                    .overlay(alignment: .top) {
                        Capsule().fill(.white.opacity(0.25)).frame(width: 36, height: 5).padding(.top, 6)
                    }
                    .offset(y: reduced ? 0 : drag)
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
                .transition(reduced ? .opacity : .move(edge: .bottom))
                .accessibilityHidden(showingHat)
                .allowsHitTesting(!showingHat)
                .task(id: store.offerQuest) {
                    guard store.offerQuest else { return }
                    do { try await Task.sleep(for: .milliseconds(1050)) } catch { return }
                    guard store.offerQuest, !invite, !change, drag == 0 else { return }
                    withAnimation(.easeOut(duration: reduced ? 0.12 : 0.34)) { showingHat = true }
                }
                .onDisappear { showingHat = false }
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape) { store.dismissCandidate() }
                if showingHat {
                    QuestMoment(kind: candidate.destination.category) {
                        store.offerQuest = false
                        withAnimation(.easeOut(duration: 0.13)) { showingHat = false }
                    }
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
        }
        .animation(reduced ? .linear(duration: 0.1) : .easeInOut(duration: visible ? 0.28 : 0.18), value: visible)
    }

    private func details(_ candidate: Candidate) -> some View {
        let place = candidate.destination
        let distance = Measurement(value: candidate.distance, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road))
        return VStack(alignment: .leading, spacing: 0) {
            CategoryPanel(kind: place.category, cropped: true)
                .frame(height: 168).clipShape(.rect(cornerRadius: 16))
                .overlay(alignment: .topTrailing) {
                    Button { store.dismissCandidate() } label: {
                        Image(systemName: "xmark").font(.subheadline.bold()).foregroundStyle(.white)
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
                }.foregroundStyle(.white).accessibilityLabel("Share plan")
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
        .padding(.horizontal, 20).padding(.top, 22)
        .disabled(store.saving)
    }
}
