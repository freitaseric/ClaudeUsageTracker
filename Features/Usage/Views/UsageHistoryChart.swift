import Charts
import SwiftUI

/// Mini gráfico da utilização da sessão nas últimas 24 horas.
struct UsageHistoryChart: View {
    let samples: [UsageSample]

    var body: some View {
        Chart(samples, id: \.date) { sample in
            LineMark(
                x: .value("Hora", sample.date),
                y: .value("Sessão", sample.session)
            )
            .interpolationMethod(.monotone)
            .foregroundStyle(.orange)

            AreaMark(
                x: .value("Hora", sample.date),
                y: .value("Sessão", sample.session)
            )
            .interpolationMethod(.monotone)
            .foregroundStyle(.orange.opacity(0.15))
        }
        .chartYScale(domain: 0 ... 100)
        .chartYAxis {
            AxisMarks(values: [0, 50, 100]) { value in
                AxisGridLine()
                AxisValueLabel("\(value.as(Int.self) ?? 0)%")
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisValueLabel(format: .dateTime.hour())
            }
        }
        .frame(height: 70)
        .accessibilityLabel("Histórico de utilização da sessão nas últimas 24 horas")
    }
}
