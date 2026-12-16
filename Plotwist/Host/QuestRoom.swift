import SwiftUI

/// Coordinates relative to the 393-point composition, below the title.
struct QuestRoom: View {
    let active: Quest?
    let lifting: Bool
    let draw: () -> Void
    @Environment(HostStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { box in
            let scale = min(1, (box.size.width + 40) / 393)
            ZStack(alignment: .topLeading) {
                floor
                MysteryDoor(angle: active == nil ? 30 : 40, room: true)
                    .frame(width: 132, height: 204.6).offset(x: 24, y: 8)
                if let active {
                    KeyHat(drawing: false, drawn: true).frame(width: 200, height: 208).offset(x: 136, y: 318)
                    HangingQuestTag(quest: active, kind: store.journal.standalone == nil ? store.journal.plan?.destination.category : nil)
                } else {
                    if !store.journal.keys.isEmpty { rail.offset(x: 212, y: 26) }
                    Button(action: draw) {
                        KeyHat(drawing: lifting).frame(width: 240, height: 250)
                    }
                    .buttonStyle(.plain).accessibilityLabel("Draw from the hat")
                    .offset(x: 116, y: 236)
                }
            }
            .frame(width: 393, height: 490, alignment: .topLeading)
            .scaleEffect(scale, anchor: .top)
            .position(x: box.size.width / 2, y: 245)
        }
        .frame(height: active == nil ? 490 : 430)
        .accessibilityElement(children: .contain)
        if let active, typeSize.isAccessibilitySize {
            Text(active.text).font(.title2.bold())
        }
    }

    private var floor: some View {
        ZStack(alignment: .topLeading) {
            glow(opacity: 0.12).frame(width: 240, height: 340).position(x: 103, y: 118)
            ForEach(0..<2) { i in
                Path { path in
                    let y: CGFloat = active == nil ? 490 : 520
                    path.addLines(i == 0
                        ? [.init(x: 33, y: 203), .init(x: 147, y: 203), .init(x: 372, y: y), .init(x: 120, y: y)]
                        : [.init(x: 27, y: 203), .init(x: 153, y: 203), .init(x: 420, y: y + 30), .init(x: 70, y: y + 30)])
                    path.closeSubpath()
                }
                .fill(.linearGradient(colors: [.twist.opacity(0.30), .twist.opacity(0.12), .clear],
                                      startPoint: .topLeading, endPoint: UnitPoint(x: 0.35, y: 1)))
                .opacity(i == 0 ? 0.8 : 0.4)
            }
            glow(opacity: 0.22).frame(width: 260, height: 68).position(x: 236, y: active == nil ? 440 : 480)
        }.frame(width: 393, height: 490).allowsHitTesting(false)
    }

    private func glow(opacity: Double) -> some View {
        Ellipse().fill(.ellipticalGradient(colors: [.twist.opacity(opacity), .clear]))
    }

    private var rail: some View {
        NavigationLink {
            CollectionView(keys: store.journal.keys)
        } label: {
            VStack(spacing: 0) {
                Capsule().fill(Color.edge).frame(width: 150, height: 6)
                HStack(spacing: 21) {
                    ForEach(0..<min(3, store.journal.keys.count), id: \.self) { index in
                        Image(["key-a","key-b","key-c"][index]).resizable()
                            .frame(width: 22, height: 56)
                            .rotationEffect(.degrees([6, -4, 8][index]), anchor: .top)
                    }
                }.padding(.top, 3)
                HStack(spacing: 8) {
                    Text("Collected keys")
                    Image(systemName: "chevron.right")
                }.font(.footnote).foregroundStyle(Color.mist).padding(.top, 23)
            }.contentShape(Rectangle())
        }
        .accessibilityLabel("Collected keys, \(store.journal.keys.count)")
    }

}

struct HangingQuestTag: View {
    let quest: Quest
    let kind: Activity.Kind?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: CGPoint(x: 206, y: 80))
                path.addLine(to: CGPoint(x: 196, y: 132))
            }.stroke(Color.mist, lineWidth: 1.5)
            Image("key-a").rotationEffect(.degrees(-90)).position(x: 226, y: 70)
            VStack(alignment: .leading, spacing: 8) {
                if let kind {
                    Text("For your \(kind.displayName.lowercased()) outing")
                        .font(.footnote).foregroundStyle(Color.black.opacity(0.65))
                }
                Text(quest.text).font(.title2.weight(.semibold)).minimumScaleFactor(0.72)
                    .foregroundStyle(Color.canvas)
            }
            .frame(width: 236, height: 112, alignment: .topLeading)
            .padding(.top, 44).padding(.bottom, 20).padding(.horizontal, 22)
            .background { Image("tag-back-text").resizable() }
            .rotationEffect(.degrees(-3), anchor: .top)
            .offset(x: 56.5, y: 112)
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
    }
}
