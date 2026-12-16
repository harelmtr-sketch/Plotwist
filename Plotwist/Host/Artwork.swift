import SwiftUI

extension Color {
    static let canvas = Color(white: 16/255)
    static let panel = Color(red: 29/255, green: 29/255, blue: 31/255)
    static let twist = Color(red: 1, green: 211/255, blue: 61/255)
    static let mist = Color(white: 0.68)
    static let edge = Color(white: 0.24)
    static let paper = Color(red: 1, green: 0.95, blue: 0.82)
}

struct GoldButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(Color.canvas)
            .frame(maxWidth: .infinity).padding(.vertical, 16)
            .background(Color.twist, in: .rect(cornerRadius: 15))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct Page<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16, content: content)
                    .frame(maxWidth: 520)
                    .padding(.horizontal, 20).padding(.vertical, 16)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color.canvas.ignoresSafeArea())
    }
}

private struct Arch: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.width / 2
        return Path { path in
            path.move(to: CGPoint(x: 0, y: rect.height))
            path.addArc(center: CGPoint(x: r, y: r), radius: r, startAngle: .degrees(180),
                        endAngle: .degrees(360), clockwise: false)
            path.addLine(to: CGPoint(x: rect.width, y: rect.height))
            path.closeSubpath()
        }
    }
}

struct MysteryDoor: View {
    var phase: HostStore.Phase = .idle
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        GeometryReader { box in
            let w = box.size.width
            let h = box.size.height
            let open = phase == .opening && !reduced
            ZStack {
                Ellipse().fill(Color.twist.opacity(phase == .idle ? 0.11 : 0.25)).blur(radius: w * 0.22)
                Path { path in
                    path.move(to: CGPoint(x: 0.17*w, y: 0.87*h))
                    path.addLine(to: CGPoint(x: 0.83*w, y: 0.87*h))
                    path.addLine(to: CGPoint(x: w, y: h))
                    path.addLine(to: CGPoint(x: 0, y: h))
                }.fill(.linearGradient(colors: [.twist.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom))
                ZStack {
                    Arch().fill(Color.edge).overlay(Arch().stroke(.white.opacity(0.24), lineWidth: 1.5))
                    Arch().fill(.linearGradient(colors: [.twist, .paper, .twist], startPoint: .top, endPoint: .bottom))
                        .padding(w * 0.038).shadow(color: .twist.opacity(0.65), radius: w * 0.05)
                    ZStack {
                        Arch().fill(.linearGradient(colors: [Color(white: 0.23), .panel], startPoint: .topLeading, endPoint: .bottomTrailing))
                        Arch().stroke(.white.opacity(0.15), lineWidth: w * 0.005).padding(w * 0.04)
                        Text("?").font(.system(size: w * 0.33, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.twist).offset(y: -h * 0.085)
                        Circle().fill(Color.twist).frame(width: w * 0.061)
                            .shadow(color: .black.opacity(0.8), radius: 3, y: 3)
                            .offset(x: w * 0.205, y: h * 0.08)
                    }
                    .padding(w * 0.044)
                    .rotation3DEffect(.degrees(open ? 86 : reduced ? 0 : 16), axis: (0, 1, 0), anchor: .leading, perspective: 0.42)
                }
                .frame(width: w * 0.72, height: h * 0.82).offset(y: -h * 0.035)
                ForEach(0..<3) { i in
                    Image(systemName: "sparkle").font(.system(size: w * [0.07,0.04,0.05][i]))
                        .foregroundStyle(Color.twist)
                        .offset(x: w * [-0.4,0.37,0.43][i], y: h * [-0.21,-0.34,0.13][i])
                }
            }
            .animation(reduced ? nil : .easeInOut(duration: open ? 0.72 : 0.18), value: phase)
        }
        .aspectRatio(0.8, contentMode: .fit).accessibilityHidden(true)
    }
}

struct KeyHat: View {
    var drawing: Bool
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack {
                Ellipse().fill(.black).frame(width: w*0.84, height: w*0.21).offset(y: -w*0.05)
                ForEach(0..<3) { index in
                    VStack(spacing: -2) {
                        Circle().strokeBorder(Color.twist, lineWidth: w*0.034)
                            .frame(width: w*0.15, height: w*0.15)
                        Rectangle().fill(Color.twist).frame(width: w*0.042, height: w*0.23)
                            .overlay(alignment: .bottomLeading) {
                                Rectangle().fill(Color.twist).frame(width: w*0.095, height: w*0.043)
                            }
                    }
                    .rotationEffect(.degrees([-26,0,26][index]))
                    .offset(x: w * [-0.20,0,0.20][index], y: -w * (index == 1 ? (drawing ? 0.48 : 0.22) : 0.145))
                }
                Path { p in
                    p.move(to: .init(x: w*0.13, y: w*0.43))
                    p.addLine(to: .init(x: w*0.23, y: w*0.81))
                    p.addQuadCurve(to: .init(x: w*0.77, y: w*0.81), control: .init(x: w*0.50, y: w*0.92))
                    p.addLine(to: .init(x: w*0.87, y: w*0.43))
                }.fill(.linearGradient(colors: [.edge, .panel], startPoint: .leading, endPoint: .trailing))
                Ellipse().trim(from: 0, to: 0.5).stroke(Color.twist, lineWidth: w*0.06)
                    .frame(width: w*0.67, height: w*0.19).offset(y: w*0.03)
                Ellipse().trim(from: 0, to: 0.5).stroke(Color(white: 0.31), style: .init(lineWidth: w*0.06, lineCap: .round))
                    .frame(width: w*0.86, height: w*0.21).offset(y: -w*0.05)
            }.frame(width: w, height: w).rotationEffect(.degrees(drawing ? 4 : -6))
        }
        .aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
    }
}
