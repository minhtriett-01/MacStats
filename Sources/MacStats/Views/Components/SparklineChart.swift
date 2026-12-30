import SwiftUI
import Charts

struct SparklineChart: View {
    let values: [Double]
    var color: Color
    var secondaryValues: [Double]? = nil
    var secondaryColor: Color = .orange
    var minY: Double = 0
    var maxY: Double? = nil
    var height: CGFloat = 44
    var showBaseline: Bool = false

    private var computedMaxY: Double {
        if let maxY { return max(minY + 1, maxY) }
        let peak1 = values.max() ?? 0
        let peak2 = secondaryValues?.max() ?? 0
        let peak = max(peak1, peak2)
        return max(minY + 1, peak * 1.15)
    }

    var body: some View {
        if values.count < 2 {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(color.opacity(0.08))
                .frame(height: height)
                .overlay(
                    Rectangle()
                        .fill(color.opacity(0.28))
                        .frame(height: 1.5)
                        .padding(.horizontal, 6)
                        .offset(y: height * 0.25)
                )
        } else {
            Chart {
                ForEach(Array(values.enumerated()), id: \.offset) { idx, val in
                    AreaMark(
                        x: .value("t", idx),
                        yStart: .value("base", minY),
                        yEnd: .value("v", max(minY, val)),
                        series: .value("Series", "primary")
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [color.opacity(0.32), color.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("t", idx),
                        y: .value("v", max(minY, val)),
                        series: .value("Series", "primary")
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(color)
                    .lineStyle(StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round))
                }

                if let secondary = secondaryValues, secondary.count >= 2 {
                    ForEach(Array(secondary.enumerated()), id: \.offset) { idx, val in
                        LineMark(
                            x: .value("t", idx),
                            y: .value("v2", max(minY, val)),
                            series: .value("Series", "secondary")
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(secondaryColor)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(showBaseline ? .automatic : .hidden)
            .chartYScale(domain: minY...computedMaxY)
            .chartLegend(.hidden)
            .frame(height: height)
        }
    }
}
