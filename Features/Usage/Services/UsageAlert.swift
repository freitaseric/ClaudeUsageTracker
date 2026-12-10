import Foundation
import UserNotifications

enum UsageAlert: Equatable {
    case sessionThreshold(Int)
    case weeklyThreshold(Int)
    case sessionReset

    var title: String {
        switch self {
        case .sessionThreshold, .sessionReset:
            L10n.string("Sessão atual")
        case .weeklyThreshold:
            L10n.string("Limite semanal")
        }
    }

    var body: String {
        switch self {
        case let .sessionThreshold(value):
            L10n.format("Você já usou %lld%% da sessão atual.", value)
        case let .weeklyThreshold(value):
            L10n.format("Você já usou %lld%% do limite semanal.", value)
        case .sessionReset:
            L10n.string("A sessão foi reiniciada. Seu limite está disponível novamente.")
        }
    }

    var identifier: String {
        switch self {
        case let .sessionThreshold(value): "session-\(value)"
        case let .weeklyThreshold(value): "weekly-\(value)"
        case .sessionReset: "session-reset"
        }
    }
}

enum UsageAlertPolicy {
    static let thresholds = [80, 95]

    /// Alertas gerados ao passar de `previous` para `current`.
    /// Sem leitura anterior não há alertas, para não notificar a cada abertura do app.
    static func alerts(previous: UsageSnapshot?, current: UsageSnapshot) -> [UsageAlert] {
        guard let previous else {
            return []
        }

        var result: [UsageAlert] = []

        if let value = crossed(from: previous.sessionPercentage, to: current.sessionPercentage) {
            result.append(.sessionThreshold(value))
        }
        if let value = crossed(from: previous.weeklyPercentage, to: current.weeklyPercentage) {
            result.append(.weeklyThreshold(value))
        }
        if previous.sessionPercentage > current.sessionPercentage {
            result.append(.sessionReset)
        }

        return result
    }

    /// Maior limiar ultrapassado de baixo para cima.
    private static func crossed(from old: Int, to new: Int) -> Int? {
        thresholds.last { old < $0 && new >= $0 }
    }
}

@MainActor
protocol UsageNotifying: AnyObject {
    func requestAuthorization()
    func deliver(_ alert: UsageAlert)
}

@MainActor
final class UserNotificationCenterNotifier: UsageNotifying {
    private var center: UNUserNotificationCenter {
        UNUserNotificationCenter.current()
    }

    func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func deliver(_ alert: UsageAlert) {
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: alert.identifier,
            content: content,
            trigger: nil
        )
        center.add(request)
    }
}
