
import Charts
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var monitor: UsageMonitor
    @Environment(\.openWindow) private var openWindow
    @State private var launchAtLogin = LoginItemService.isEnabled

    private var connectionText: String {
        switch monitor.connectionStatus {
        case .error where monitor.needsLogin:
            "Sessão expirada"
        case .waiting:
            "Aguardando"
        case .updating:
            "Atualizando"
        case .connected:
            "Conectado"
        case .error:
            "Erro na conexão"
        }
    }

    private var connectionColor: Color {
        switch monitor.connectionStatus {
        case .waiting:
            .gray
        case .updating:
            .orange
        case .connected:
            .green
        case .error:
            .red
        }
    }
    
    private var recentSessionSamples: [UsageSample] {
        let cutoff = Date().addingTimeInterval(-24 * 3_600)
        return monitor.history.filter { $0.date >= cutoff }
    }

    private func sessionProjection(for snapshot: UsageSnapshot) -> String? {
        UsageProjection.sessionETA(
            samples: monitor.history,
            now: Date(),
            resetsAt: snapshot.sessionResetsAt
        ).map(UsageProjection.text(eta:))
    }

    private func weeklyProjection(for snapshot: UsageSnapshot) -> String? {
        UsageProjection.weeklyETA(
            samples: monitor.history,
            now: Date(),
            resetsAt: snapshot.weeklyResetsAt
        ).map(UsageProjection.text(eta:))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {

            // Cabeçalho
            HStack {
                Image(systemName: "sparkles")
                    .foregroundStyle(.orange)

                Text("Claude Usage")
                    .font(.headline)

                Spacer()

                Button {
                    monitor.requestRefresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.glass)
                .help("Atualizar dados")
            }

            Divider()

            // Última atualização
            HStack {
                Text("Última atualização")
                    .foregroundStyle(.secondary)

                Spacer()

                Text(
                    monitor.lastUpdatedAt?.formatted(
                        date: .omitted,
                        time: .shortened
                    ) ?? "Aguardando"
                )
                .monospacedDigit()
            }
            .font(.caption)

            // Indicadores de utilização
            if let snapshot = monitor.snapshot {
                VStack(alignment: .leading, spacing: 22) {
                    UsageRow(
                        title: "Sessão atual",
                        percentage: snapshot.sessionPercentage,
                        resetsAt: snapshot.sessionResetsAt,
                        projection: sessionProjection(for: snapshot)
                    )

                    UsageRow(
                        title: "Esta semana",
                        percentage: snapshot.weeklyPercentage,
                        resetsAt: snapshot.weeklyResetsAt,
                        projection: weeklyProjection(for: snapshot)
                    )

                    if recentSessionSamples.count >= 2 {
                        UsageHistoryChart(samples: recentSessionSamples)
                    }
                }
            }

            if monitor.needsLogin {
                Label(
                    "Sua sessão no Claude expirou. Entre novamente para continuar atualizando.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.caption)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
            }

            // Conexão
            Button {
                openWindow(id: "claude-login")
            } label: {
                Label(
                    "Conectar Claude",
                    systemImage: "person.crop.circle.badge.checkmark"
                )
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(monitor.needsLogin ? .orange : nil)

            Divider()

            Toggle("Iniciar no login", isOn: $launchAtLogin)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .font(.caption)
                .onChange(of: launchAtLogin) { _, enabled in
                    if !LoginItemService.setEnabled(enabled) {
                        launchAtLogin = LoginItemService.isEnabled
                    }
                }

            // Rodapé
            HStack {
                Text("Claude Pro")
                    .foregroundStyle(.secondary)

                Spacer()

                Circle()
                    .fill(connectionColor)
                    .frame(width: 7, height: 7)

                Text(connectionText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(width: 320)
    }
}
