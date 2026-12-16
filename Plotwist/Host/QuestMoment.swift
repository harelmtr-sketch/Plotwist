import SwiftUI

struct QuestMoment: View {
    let kind: Activity.Kind
    let skip: () -> Void
    @Environment(HostStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var settled = false
    @State private var shown = Set<String>()
    @State private var quest: Quest?
    @State private var lifting = false
    @State private var ready = false

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { box in
                let scale = min(1, box.size.width / 393, box.size.height / 640)
                ZStack(alignment: .topLeading) {
                    KeyHat(drawing: false, drawn: ready, pulling: lifting)
                        .frame(width: ready ? 200 : 300, height: ready ? 208 : 312.5)
                        .position(x: 196.5, y: ready ? 500 : 417)
                        .id(reduced && ready)
                        .transition(.opacity)
                        .scaleEffect(settled || reduced ? 1 : 0.6, anchor: .center)
                    if ready, let quest {
                        HangingQuestTag(quest: quest, kind: kind)
                            .offset(y: 62)
                    }
                }
                .frame(width: 393, height: 640, alignment: .topLeading)
                .scaleEffect(scale)
                .position(x: box.size.width / 2, y: box.size.height / 2)
            }
            .overlay(alignment: .topTrailing) {
                if ready {
                    Button("Skip", action: skip).font(.headline).frame(minHeight: 44).padding(.trailing, 20)
                }
            }
            if ready, typeSize.isAccessibilitySize, let quest {
                ScrollView { Text(quest.text).padding() }.frame(maxHeight: 160)
            }
            VStack(spacing: 12) {
                Button(ready ? "Accept quest" : "Pull a side quest") {
                    if ready, let quest {
                        Task { await store.accept(quest: quest) }
                    } else { draw() }
                }.buttonStyle(GoldButton())
                Button(ready ? "Draw another" : "Skip") {
                    if ready { draw() } else { skip() }
                }.buttonStyle(NeutralButton(font: .subheadline.weight(.medium)))
            }
            .padding(.horizontal, 20)
            .opacity(quest == nil || ready ? 1 : 0)
            .disabled(!settled || (quest != nil && !ready))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.canvas.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, skip)
        .onAppear {
            withAnimation(reduced ? nil : .spring(duration: 0.36, bounce: 0.24)) { settled = true }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: quest?.id) { _, id in
            id != nil && store.journal.filters.haptics
        }
        .task(id: quest?.id) {
            guard quest != nil else { return }
            do {
                if !reduced {
                    try await Task.sleep(for: .milliseconds(40))
                    withAnimation(.easeOut(duration: 0.42)) { lifting = true }
                    try await Task.sleep(for: .milliseconds(700))
                }
                withAnimation(.easeOut(duration: reduced ? 0.12 : 0.23)) {
                    lifting = false
                    ready = true
                }
            } catch { return }
        }
    }

    private func draw() {
        let recent = store.journal.keys.prefix(5).map(\.quest.text)
        let text = QuestDeck.draw(for: kind, avoiding: shown.union(recent), partySize: store.journal.filters.headcount)
        shown.insert(text)
        ready = false
        quest = Quest(text: text)
    }
}
