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
extension Switch {
    var accent: Color {
        Color(
            rgb: [0x8fe4d1, 0xffb77e, 0xf0daab, 0xafbcff, 0xffacbf, 0xb9df79, 0xb1c9d4, 0xff937b][rawValue])
    }
    var shadow: Color {
        Color(
            rgb: [0x21695f, 0x954425, 0x876740, 0x404698, 0x983d65, 0x4e742d, 0x435b6c, 0x9c342c][rawValue])
    }
    var high: Color {
        Color(
            rgb: [0xd0fff0, 0xffe3bd, 0xfff6e1, 0xe2e7ff, 0xffe1ee, 0xf0ffc4, 0xe6f3f5, 0xffdfc9][rawValue])
    }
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
    let sound: Switch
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
    let sound: Switch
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
            Keycap(sound: .pebble, size: 565).rotationEffect(.degrees(-10))
        }.frame(width: 1024, height: 1024)
    }
}
