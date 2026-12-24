import SwiftUI

/// Свечение по краю панели: переливается по кругу и разгорается от голоса, как у Apple Intelligence.
struct VoiceGlow: View {
    var level: Double
    var active: Bool
    var cornerRadius: CGFloat
    @State private var turn = 0.0

    private static let colors: [Color] = [
        Color(red: 0.36, green: 0.55, blue: 1.0), Color(red: 0.62, green: 0.40, blue: 1.0),
        Color(red: 1.0, green: 0.38, blue: 0.68), Color(red: 1.0, green: 0.62, blue: 0.30),
        Color(red: 0.36, green: 0.78, blue: 1.0), Color(red: 0.36, green: 0.55, blue: 1.0),
    ]

    var body: some View {
        let intensity = active ? 0.45 + min(1, level) * 0.55 : 0.25
        ZStack {
            gradient
                .mask(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(lineWidth: 10 + level * 14))
                .blur(radius: 16 + level * 12)
                .opacity(intensity * 0.9)
            gradient
                .mask(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(lineWidth: 1.6))
                .opacity(0.55 + intensity * 0.45)
        }
        .animation(.smooth(duration: 0.25), value: level)
        .animation(.smooth(duration: 0.6), value: active)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.linear(duration: 7).repeatForever(autoreverses: false)) { turn = 360 }
        }
    }

    private var gradient: some View {
        GeometryReader { geometry in
            let side = max(geometry.size.width, geometry.size.height) * 1.6
            AngularGradient(colors: Self.colors, center: .center)
                .frame(width: side, height: side)
                .rotationEffect(.degrees(turn))
                .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
    }
}

/// Волна голоса: три синусоиды, амплитуда идёт за громкостью, фаза — за временем.
struct VoiceWave: View {
    let levels: [Float]
    var tint: Color = .accentColor

    var body: some View {
        Canvas { context, size in
            let level = CGFloat(levels.suffix(6).reduce(0, +) / Float(max(1, min(6, levels.count))))
            let time = Date.now.timeIntervalSinceReferenceDate
            let mid = size.height / 2
            let layers: [(speed: Double, frequency: Double, scale: CGFloat, opacity: Double)] = [
                (2.2, 1.6, 1.0, 0.95), (-1.7, 2.3, 0.7, 0.55), (1.3, 3.1, 0.45, 0.35),
            ]
            for layer in layers {
                var path = Path()
                let amplitude = max(1.5, level * mid * 0.92) * layer.scale
                for step in stride(from: 0, through: size.width, by: 2) {
                    let x = step / size.width
                    // Затухание к краям делает волну «из центра».
                    let envelope = sin(x * .pi)
                    let y = mid + sin(x * .pi * 2 * layer.frequency + time * layer.speed) * amplitude * envelope
                    if step == 0 { path.move(to: CGPoint(x: step, y: y)) } else { path.addLine(to: CGPoint(x: step, y: y)) }
                }
                context.stroke(path, with: .linearGradient(
                    Gradient(colors: [tint.opacity(0), tint.opacity(layer.opacity), tint.opacity(0)]),
                    startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)), lineWidth: 2)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Мерцающая полоса, пока собирается задача.
struct Shimmer: View {
    @State private var offset: CGFloat = -1

    var body: some View {
        GeometryReader { geometry in
            LinearGradient(colors: [.clear, .white.opacity(0.35), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: geometry.size.width * 0.4)
                .offset(x: offset * geometry.size.width)
        }
        .onAppear {
            withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) { offset = 1.2 }
        }
        .allowsHitTesting(false)
    }
}
