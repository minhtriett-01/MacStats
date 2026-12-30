import SwiftUI
import MacStatsCore

struct ThermalGaugeView: View {
    let celsius: Double?
    let unit: TemperatureUnit
    var size: CGFloat = 86
    var lineWidth: CGFloat = 8
    var caption: String? = nil

    private var normalized: Double {
        guard let c = celsius, c.isFinite else { return 0 }
        return min(1, max(0, (c - 25.0) / 80.0))
    }

    private var activeColor: Color {
        ThermalPalette.color(forCelsius: celsius)
    }

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0.14, to: 0.86)
                .stroke(
                    Color.primary.opacity(0.10),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(90))

            Circle()
                .trim(from: 0.14, to: 0.14 + (0.72 * normalized))
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            .teal,
                            .green,
                            .orange,
                            .red
                        ]),
                        center: .center,
                        startAngle: .degrees(140),
                        endAngle: .degrees(400)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(90))
                .animation(.spring(response: 0.5, dampingFraction: 0.8), value: normalized)

            VStack(spacing: 1) {
                Text(MPFormat.temp(celsius, unit: unit))
                    .font(.system(size: size * 0.285, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                if let caption {
                    Text(caption)
                        .font(.system(size: max(11, size * 0.135), weight: .semibold))
                        .foregroundStyle(activeColor)
                        .lineLimit(1)
                }
            }
            .offset(y: -2)
        }
        .frame(width: size, height: size)
    }
}

struct ProgressRingView: View {
    let fraction: Double
    let centerText: String
    var subText: String? = nil
    var color: Color
    var size: CGFloat = 76
    var lineWidth: CGFloat = 7.5

    var body: some View {
        let clamped = min(1, max(0, fraction))
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.10), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.35), value: clamped)
            VStack(spacing: 1) {
                Text(centerText)
                    .font(.system(size: size * 0.265, weight: .bold))
                    .monospacedDigit()
                if let subText {
                    Text(subText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .frame(width: size, height: size)
    }
}
