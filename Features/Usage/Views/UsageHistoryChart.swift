import Charts
import SwiftUI

/// Mini gráfico da utilização da sessão nas últimas 24 horas.
struct UsageHistoryChart: View {
    let samples: [UsageSample]

    var body: some View {
        Chart {
            ForEach(samples, id: \.date) { sample in
                AreaMark(
                    x: .value("Hora", sample.date),
                    y: .value("Sessão", sample.session)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(
                    .linearGradient(
                        colors: [UsageTheme.brandSpark.opacity(0.24), UsageTheme.brandSpark.opacity(0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Hora", sample.date),
                    y: .value("Sessão", sample.session)
                )
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .foregroundStyle(UsageTheme.brandSpark)
            }

            if let last = samples.last {
                PointMark(
                    x: .value("Hora", last.date),
                    y: .value("Sessão", last.session)
                )
                .symbolSize(30)
                .foregroundStyle(UsageTheme.brandSpark)
            }
        }
        .chartYScale(domain: 0 ... 100)
        .chartYAxis {
            AxisMarks(values: [0, 50, 100]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: value.as(Int.self) == 50 ? [2, 3] : []))
                    .foregroundStyle(UsageTheme.hairline)
                AxisValueLabel {
                    Text("\(value.as(Int.self) ?? 0)%")
                        .font(UsageTheme.smallFont)
                        .monospacedDigit()
                        .foregroundStyle(UsageTheme.inkMuted)
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisValueLabel(format: .dateTime.hour())
                    .font(UsageTheme.smallFont)
                    .foregroundStyle(UsageTheme.inkMuted)
            }
        }
        .frame(height: 92)
        .accessibilityLabel("Histórico de utilização da sessão nas últimas 24 horas")
    }
}
