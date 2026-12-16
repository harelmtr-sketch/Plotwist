import SwiftUI

extension Color {
    static let canvas = Color(white: 16 / 255)
    static let raised = Color(red: 42 / 255, green: 42 / 255, blue: 45 / 255)
    static let panel = Color(red: 29 / 255, green: 29 / 255, blue: 31 / 255)
    static let twist = Color(white: 245 / 255)
    static let mist = Color(white: 161 / 255)
    static let edge = Color(white: 49 / 255)
    static let paper = Color(red: 244 / 255, green: 244 / 255, blue: 242 / 255)
    static let positive = Color(red: 123 / 255, green: 196 / 255, blue: 143 / 255)
    static let negative = Color(red: 224 / 255, green: 122 / 255, blue: 111 / 255)
}

struct LocationButton: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduced

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label.opacity(pressed ? 0.88 : 1)
            .scaleEffect(pressed && !reduced ? 0.97 : 1)
            .animation(reduced ? nil : .easeOut(duration: 0.1), value: pressed)
    }
}

struct GoldButton: ButtonStyle {
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let motion: Animation = pressed ? .easeOut(duration: 0.14) : .spring(duration: 0.26, bounce: 0.18)
        return configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(Color.canvas)
            .frame(maxWidth: .infinity).padding(.vertical, compact ? 13 : 16).frame(minHeight: compact ? 48 : 54)
            .background(Color.twist, in: Capsule())
            .brightness(reduced && pressed ? -0.12 : 0)
            .scaleEffect(pressed && !reduced ? 0.92 : 1)
            .animation(reduced ? nil : motion, value: pressed)
            .contentShape(Capsule())
    }
}

struct Page<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12, content: content)
                    .frame(maxWidth: 520)
                    .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 16)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color.canvas.ignoresSafeArea())
    }
}

struct NeutralButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline.weight(.bold)).foregroundStyle(Color.twist)
            .frame(maxWidth: .infinity).padding(.vertical, 16).frame(minHeight: 54)
            .background(Color.raised, in: Capsule())
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

extension Activity.Kind {
    var illustrationName: String {
        self == .bowling ? "category-bowling-example" : "category-\(rawValue)"
    }

    var illustration: UIImage? { UIImage(named: illustrationName) }
}

/// The original silhouettes are dark on a bright panel. Use their inverse
/// luminance as an alpha mask so the cutouts show the surface behind them.
struct CategoryGlyph: View {
    let kind: Activity.Kind

    var body: some View {
        GeometryReader { box in
            if let image = kind.illustration {
                // Bounds in the common 240 × 372 artboard, excluding the empty header.
                let top: CGFloat = [.bowling, .cinema, .food].contains(kind) ? 186 : 118
                let bottom: CGFloat = kind == .pool ? 346 : 326
                let scale = min(box.size.width / 208, box.size.height / (bottom - top))
                kind.artColor.mask {
                    Image(uiImage: image).resizable()
                        .colorInvert().contrast(3).luminanceToAlpha()
                        .frame(width: 240 * scale, height: 372 * scale)
                        .position(x: box.size.width / 2, y: box.size.height / 2 + (186 - (top + bottom) / 2) * scale)
                }
            } else {
                Image(systemName: kind.art).resizable().scaledToFit()
                    .foregroundStyle(kind.artColor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

struct CategoryBadge: View {
    let category: Activity.Kind

    var body: some View {
        CategoryGlyph(kind: category).padding(4)
            .frame(width: 60, height: 60)
            .background(Color.canvas, in: RoundedRectangle(cornerRadius: 12))
    }
}

struct ApertureShade: View {
    var body: some View {
        Rectangle().fill(.ellipticalGradient(
            colors: [.canvas.opacity(0.39), .canvas.opacity(0.58), .canvas],
            center: UnitPoint(x: 0.5, y: 0.82), startRadiusFraction: 0, endRadiusFraction: 0.52))
        .allowsHitTesting(false)
    }
}

struct MysteryDoor: View {
    var phase: HostStore.Phase = .idle
    var idleSway = false
    var angle = 12.0
    var room = false
    var revealed = false
    @Environment(\.scenePhase) private var scene
    var category: Activity.Kind?
    @Environment(\.accessibilityReduceMotion) private var reduced

    @State private var turning = false
    private var open: Bool { category != nil || revealed || ((phase == .opening || phase == .popping) && !reduced) }

    var body: some View {
        ZStack {
            Image("door-aperture-dark").resizable()
            ZStack {
                Color.twist
                if let category {
                    Group {
                        if let image = category.illustration {
                            Image(uiImage: image).resizable()
                        } else {
                            GeometryReader { box in
                                Image(systemName: category.art).resizable().scaledToFit()
                                    .foregroundStyle(Color.canvas)
                                    .frame(width: box.size.width * 0.54, height: box.size.height * 0.37)
                                    .position(x: box.size.width * 0.53, y: box.size.height * 0.66)
                            }
                        }
                    }
                    .transition(reduced ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
                }
                ApertureShade().opacity(open ? 1 : 0)
                    .animation(reduced ? nil : .easeOut(duration: 0.16), value: open)
            }
            .mask { Image("door-light-aperture").resizable() }
            .animation(reduced ? nil : .spring(duration: 0.46, bounce: 0.06), value: category)
            if !room {
                Image("door-light-floor-ajar").resizable().opacity(open ? 0 : 1)
                Image("door-light-floor-open").resizable().opacity(open ? 1 : 0)
            }
            Image("door-light-threshold").resizable()
            Image("door-frame").resizable()
            let swaying = idleSway && !reduced && phase == .idle && scene == .active
            TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !swaying)) { tick in
                let sway = swaying ? 1.0 * sin(tick.date.timeIntervalSinceReferenceDate * .pi / 2) : 0
                ZStack {
                    Image("door-leaf").resizable()
                    Image("door-hinge").resizable()
                    Image("door-emblem").renderingMode(.template).resizable().foregroundStyle(Color.twist)
                    Image("door-handle").resizable()
                        .rotationEffect(
                            .degrees(turning && !reduced ? -14 : 0),
                            anchor: UnitPoint(x: 198 / 240, y: 188 / 372))
                        .animation(reduced ? nil : .easeOut(duration: 0.14), value: turning)
                }
                .rotation3DEffect(
                    .degrees(open ? 85 : angle + sway), axis: (0, 1, 0),
                    anchor: UnitPoint(x: 16 / 240, y: 0.5), perspective: 0.16)
            }
        }
        .aspectRatio(240 / 372, contentMode: .fit)
        .onChange(of: phase, initial: true) { turning = phase == .finding }
        .animation(reduced ? nil : .easeInOut(duration: open ? 0.74 : 0.18), value: open)
        .accessibilityHidden(true)
    }
}

struct KeyHat: View {
    let pulling: Bool
    var body: some View {
        GeometryReader { box in
            let unit = box.size.width / 240
            ZStack(alignment: .topLeading) {
                if pulling {
                    Ellipse().fill(.ellipticalGradient(colors: [.twist.opacity(0.22), .clear]))
                        .frame(width: 240 * unit, height: 240 * unit)
                        .offset(y: -102 * unit)
                }
                Image("hat-rear-opening").resizable()
                ForEach(0..<3, id: \.self) { i in
                    Image(["key-a", "key-b", "key-c"][i]).renderingMode(.template).resizable()
                        .foregroundStyle([Activity.Kind.bowling, .pool, .cinema][i].artColor)
                        .frame(width: 44 * unit, height: 112 * unit)
                        .scaleEffect(pulling && i == 0 ? 1.6 : 1, anchor: .bottom)
                        .rotationEffect(.degrees(pulling && i == 0 ? -11 : [-18, 3, 20][i]), anchor: UnitPoint(x: 0.5, y: 80 / 112))
                        .offset(x: [66, 98, 130][i] * unit, y: [16, 4, 14][i] * unit)
                        .offset(y: pulling && i == 0 ? -10 * unit : 0)
                }
                Image("hat-base-front").resizable().saturation(0)
                if pulling {
                    ForEach(0..<2, id: \.self) { i in
                        Capsule().fill(Color.twist.opacity(0.52))
                            .frame(width: 3 * unit, height: 34 * unit)
                            .offset(x: (i == 0 ? 23 : 129) * unit, y: (i == 0 ? -9 : -34) * unit)
                    }
                }
            }
        }
        .aspectRatio(240 / 250, contentMode: .fit).accessibilityHidden(true)
    }
}
