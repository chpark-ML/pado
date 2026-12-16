import SwiftUI

extension Color {
    init(rgb: UInt32) {
        self.init(
            .sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
            blue: Double(rgb & 255) / 255, opacity: 1)
    }
    static let ink = Color(rgb: 0x15161b)
    static let quiet = Color(rgb: 0xa5a8b2)
}
extension Preset {
    var accent: Color { Color(rgb: entry.accent) }
    var shadow: Color { Color(rgb: entry.shadow) }
    var high: Color { Color(rgb: entry.highlight) }
}

struct WaveMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for row in 0..<3 {
            for step in 0...40 {
                let t = CGFloat(step) / 40
                let y = 0.23 + CGFloat(row) * 0.27 + 0.108 * cos(t * .pi * 2.0 + 0.9)
                let point = CGPoint(x: rect.minX + t * rect.width, y: rect.minY + y * rect.height)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
        return path
    }
}

struct Keycap: View {
    let sound: Preset
    let size: CGFloat
    var pressed = false
    var mini = false
    private var edge: CGFloat { size * 0.19 }
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: edge, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: sound.accent, location: 0),
                            .init(color: sound.shadow, location: 0.12),
                            .init(color: sound.accent.opacity(0.78), location: 0.28),
                            .init(color: sound.shadow, location: 0.90),
                            .init(color: sound.accent, location: 1),
                        ], startPoint: .leading, endPoint: .trailing)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: edge, style: .continuous)
                        .strokeBorder(.white.opacity(0.28), lineWidth: size * 0.009)
                )
                .frame(width: size, height: size * 0.84)
                .offset(y: size * 0.08)
                .shadow(color: .black.opacity(0.48), radius: size * 0.07, y: size * 0.09)
            RoundedRectangle(cornerRadius: edge, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [sound.high, sound.accent, sound.shadow],
                        startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: size * 0.98, height: size * 0.80)
                .offset(y: size * 0.04)
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.17, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [sound.accent, sound.high], startPoint: .top, endPoint: .bottom)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.17, style: .continuous)
                            .strokeBorder(.white.opacity(0.60), lineWidth: size * 0.014)
                    )
                    .shadow(color: sound.shadow.opacity(0.50), radius: size * 0.03, y: size * 0.028)
                RoundedRectangle(cornerRadius: size * 0.145, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                sound.shadow.opacity(0.26), sound.accent.opacity(0.40),
                                .white.opacity(0.16),
                            ], startPoint: .top, endPoint: .bottomTrailing)
                    )
                    .padding(size * 0.048)
                if !mini {
                    WaveMark()
                        .stroke(sound.shadow, style: StrokeStyle(lineWidth: size * 0.038, lineCap: .round))
                        .frame(width: size * 0.34, height: size * 0.29)
                        .shadow(color: .white.opacity(0.70), radius: 0, y: size * 0.014)
                } else {
                    Text(String(sound.name.prefix(1))).font(
                        .system(size: size * 0.33, weight: .bold, design: .rounded)
                    )
                    .foregroundStyle(sound.shadow)
                }
            }
            .frame(width: size * 0.89, height: size * 0.753)
            .offset(y: size * (pressed ? 0.008 : -0.061))
        }
        .frame(width: size, height: size)
        .scaleEffect(pressed ? 0.95 : 1, anchor: .bottom)
    }
}

struct SoundField: View {
    let sound: Preset
    var body: some View {
        ZStack {
            Color(rgb: 0x1c1e25)
            RadialGradient(
                colors: [sound.shadow.opacity(0.8), sound.shadow.opacity(0.07), .clear],
                center: UnitPoint(x: 0.5, y: 0.22), startRadius: 4, endRadius: 203)
            Canvas { ctx, size in
                for i in 0..<25 {
                    let t = CGFloat(i) / 24
                    var path = Path()
                    for x in stride(from: CGFloat(0), through: size.width + 2, by: 2) {
                        let u = x / size.width
                        let phase = 7.8 * u + t * 2.8
                        let y = 69 + (t - 0.5) * 61 + 31 * cos(phase) + 9 * sin(2 * phase + t)
                        if x == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                    ctx.stroke(
                        path, with: .color(sound.accent.opacity(0.09 + 0.20 * Double(t))), lineWidth: 0.72)
                }
            }
            LinearGradient(
                colors: [.clear, Color(rgb: 0x101116).opacity(0.78)],
                startPoint: .center, endPoint: .bottom)
        }
    }
}

struct IconArt: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 188, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(rgb: 0x31464b), Color(rgb: 0x10141c)],
                        startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 188, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.20), lineWidth: 5)
                )
                .frame(width: 830, height: 830)
                .shadow(color: .black.opacity(0.34), radius: 22, y: 23)
            Keycap(sound: Preset.all.first { $0.name == "Pebble" }!, size: 565).rotationEffect(.degrees(-10))
        }.frame(width: 1024, height: 1024)
    }
}

// Interpolate the travel before wrapping the tread so the wheel never jumps backwards.
private struct WheelTread: Shape {
    var travel: CGFloat
    var animatableData: CGFloat {
        get { travel }
        set { travel = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let phase = travel.truncatingRemainder(dividingBy: 4)
        for y in stride(from: phase - 4, through: rect.height + 4, by: 4) {
            path.addRect(CGRect(x: 0, y: y, width: rect.width, height: 1))
        }
        return path
    }
}

struct MouseIllustration: View {
    let shell: Color
    let wheel: Color
    let pressed: Bool?
    let tick: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func button(right: Bool) -> some View {
        let down = !reduceMotion && pressed == right
        return UnevenRoundedRectangle(
            topLeadingRadius: right ? 1 : 20, bottomLeadingRadius: 3,
            bottomTrailingRadius: 3, topTrailingRadius: right ? 20 : 1
        )
        .fill(
            LinearGradient(
                colors: [.white.opacity(down ? 0.15 : 0.8), shell],
                startPoint: .top, endPoint: .bottom)
        )
        .brightness(down ? -0.22 : 0)
        .offset(y: down ? 3 : 0)
    }

    var body: some View {
        ZStack {
            Capsule().fill(shell.opacity(0.55)).offset(y: 3)
            Capsule().fill(
                LinearGradient(
                    colors: [.ink, shell, .white.opacity(0.85)],
                    startPoint: .top, endPoint: .bottomTrailing))
            HStack(spacing: 1.4) {
                button(right: false)
                button(right: true)
            }.frame(height: 30).offset(y: -15)
            Capsule().fill(Color.ink).frame(width: 10, height: 20)
                .overlay {
                    Capsule().fill(wheel).frame(width: 6, height: 15)
                        .overlay {
                            WheelTread(travel: reduceMotion ? 0 : CGFloat(tick))
                                .fill(Color.ink.opacity(0.68))
                        }.clipShape(Capsule())
                }.offset(y: -11)
            WaveMark().stroke(Color.ink.opacity(0.6), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                .frame(width: 14, height: 11).offset(y: 15)
        }
        .frame(width: 40, height: 60)
        .rotationEffect(.degrees(-11 + (reduceMotion || pressed == nil ? 0 : pressed == true ? 4 : -4)))
        .shadow(color: .black.opacity(0.32), radius: 4, y: 4)
        .animation(.easeOut(duration: 0.07), value: pressed)
        .animation(.linear(duration: 0.05), value: tick)
        .accessibilityHidden(true)
    }
}
