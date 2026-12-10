import SwiftUI

/// Texto de contagem regressiva até a reinicialização de um limite de uso.
struct UsageCountdown: View {
    let resetsAt: Date?

    /// Formata o tempo restante. Recebe `now` para permitir testes determinísticos.
    nonisolated static func text(resetsAt: Date?, now: Date) -> String {
        guard let resetsAt else {
            return L10n.string("Reinicialização indisponível")
        }

        let remaining = resetsAt.timeIntervalSince(now)
        guard remaining > 0 else {
            return L10n.string("Aguardando atualização")
        }

        return L10n.format("Reinicia em %@", duration(remaining))
    }

    /// Duração compacta: "5d 12h", "4h 32min", "42min" ou "menos de 1min".
    nonisolated static func duration(_ interval: TimeInterval) -> String {
        let totalMinutes = Int(max(interval, 0) / 60)
        guard totalMinutes >= 1 else {
            return L10n.string("menos de 1min")
        }

        let days = totalMinutes / (24 * 60)
        let hours = (totalMinutes % (24 * 60)) / 60
        let minutes = totalMinutes % 60

        if days >= 1 {
            return "\(days)d \(hours)h"
        }
        if hours >= 1 {
            return "\(hours)h \(minutes)min"
        }
        return "\(minutes)min"
    }

    var body: some View {
        TimelineView(CountdownSchedule(resetsAt: resetsAt)) { context in
            Text(Self.text(resetsAt: resetsAt, now: context.date))
                .font(UsageTheme.smallFont)
                .foregroundStyle(UsageTheme.inkMuted)
                .monospacedDigit()
        }
    }
}

/// Agenda que atualiza exatamente quando o texto muda (a cada minuto alinhado ao
/// instante de reinicialização) e uma última vez logo após a reinicialização.
struct CountdownSchedule: TimelineSchedule {
    let resetsAt: Date?

    /// Pequena folga para que a atualização caia sempre depois da virada do minuto.
    static let slack: TimeInterval = 0.1

    static func dates(from start: Date, resetsAt: Date?) -> [Date] {
        guard let resetsAt else {
            return [start]
        }

        let remaining = resetsAt.timeIntervalSince(start)
        guard remaining > 0 else {
            return [start]
        }

        let lastMinute = Int(remaining / 60)
        let ticks = stride(from: lastMinute, through: 0, by: -1)
            .map { resetsAt.addingTimeInterval(-Double($0) * 60 + slack) }
            .filter { $0 > start }

        return [start] + ticks
    }

    func entries(from startDate: Date, mode _: Mode) -> some Sequence<Date> {
        Self.dates(from: startDate, resetsAt: resetsAt)
    }
}
