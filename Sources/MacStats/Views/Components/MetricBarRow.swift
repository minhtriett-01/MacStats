import SwiftUI

struct MetricBarRow: View {
    let label: String
    let valueText: String
    let fraction: Double
    var color: Color
    var barHeight: CGFloat = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 3.5) {
            HStack {
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.88))
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text(valueText)
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                let w = geo.size.width
                let fillW = max(0, min(w, w * CGFloat(max(0, min(1, fraction)))))
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(0.09))
                    Capsule(style: .continuous)
                        .fill(color)
                        .frame(width: fillW)
                        .animation(.easeOut(duration: 0.3), value: fillW)
                }
            }
            .frame(height: barHeight)
        }
    }
}

struct StatMiniTile: View {
    let label: String
    let value: String
    var color: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 15, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: OSVisualStyle.miniTileCornerRadius, style: .continuous))
    }
}
