import Foundation

/// Leitura pontual de utilização, usada para histórico e projeção.
struct UsageSample: Equatable {
    let date: Date
    let session: Int
    let weekly: Int
}

enum UsageProjection {
    static let sessionWindow: TimeInterval = 5 * 3_600
    static let weeklyWindow: TimeInterval = 7 * 86_400

    /// Tempo estimado até atingir 100% mantendo o ritmo atual (regressão linear).
    /// Retorna `nil` sem dados suficientes, sem consumo crescente ou se o
    /// limite for reiniciado antes de ser atingido.
    static func timeToLimit(
        points: [(date: Date, value: Double)],
        now: Date,
        resetsAt: Date?
    ) -> TimeInterval? {
        guard points.count >= 2, let last = points.last, last.value < 100 else {
            return nil
        }

        let origin = points[0].date
        let xs = points.map { $0.date.timeIntervalSince(origin) }
        let ys = points.map(\.value)

        guard let span = xs.last, span >= 300 else {
            return nil
        }

        let n = Double(points.count)
        let meanX = xs.reduce(0, +) / n
        let meanY = ys.reduce(0, +) / n
        let denominator = xs.reduce(0) { $0 + ($1 - meanX) * ($1 - meanX) }
        guard denominator > 0 else {
            return nil
        }

        let numerator = zip(xs, ys).reduce(0) { $0 + ($1.0 - meanX) * ($1.1 - meanY) }
        let slope = numerator / denominator // pontos percentuais por segundo
        guard slope > 0 else {
            return nil
        }

        let eta = (100 - last.value) / slope
        if let resetsAt, now.addingTimeInterval(eta) >= resetsAt {
            return nil
        }
        return eta
    }

    static func sessionETA(samples: [UsageSample], now: Date, resetsAt: Date?) -> TimeInterval? {
        timeToLimit(
            points: window(samples, length: sessionWindow, now: now, resetsAt: resetsAt)
                .map { ($0.date, Double($0.session)) },
            now: now,
            resetsAt: resetsAt
        )
    }

    static func weeklyETA(samples: [UsageSample], now: Date, resetsAt: Date?) -> TimeInterval? {
        timeToLimit(
            points: window(samples, length: weeklyWindow, now: now, resetsAt: resetsAt)
                .map { ($0.date, Double($0.weekly)) },
            now: now,
            resetsAt: resetsAt
        )
    }

    static func text(eta: TimeInterval) -> String {
        L10n.format("No ritmo atual, atinge o limite em ~%@", UsageCountdown.duration(eta))
    }

    /// Amostras da janela atual do limite (a partir do último reinício).
    private static func window(
        _ samples: [UsageSample],
        length: TimeInterval,
        now: Date,
        resetsAt: Date?
    ) -> [UsageSample] {
        let start = (resetsAt ?? now.addingTimeInterval(length)).addingTimeInterval(-length)
        return samples
            .filter { $0.date >= start && $0.date <= now }
            .sorted { $0.date < $1.date }
    }
}
