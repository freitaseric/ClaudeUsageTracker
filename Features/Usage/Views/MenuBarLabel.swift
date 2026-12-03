import SwiftUI

/// Rótulo da barra de menus: ícone e percentual da sessão atual.
struct MenuBarLabel: View {
    @ObservedObject var monitor: UsageMonitor

    static func title(for snapshot: UsageSnapshot?) -> String? {
        guard let snapshot else {
            return nil
        }
        return "\(min(max(snapshot.sessionPercentage, 0), 999))%"
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "chart.bar.fill")

            if let title = Self.title(for: monitor.snapshot) {
                Text(title)
                    .monospacedDigit()
            }
        }
    }
}
