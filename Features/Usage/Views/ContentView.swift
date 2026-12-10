
import Charts
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var monitor: UsageMonitor
    @Environment(\.openWindow) private var openWindow
    @ObservedObject private var settings = AppSettings.shared
    @State private var launchAtLogin = LoginItemService.isEnabled

    private var connectionText: String {
        switch monitor.connectionStatus {
        case .error where monitor.needsLogin:
            L10n.string("Sessão expirada")
        case .waiting:
            L10n.string("Aguardando")
        case .updating:
            L10n.string("Atualizando")
        case .connected:
            L10n.string("Conectado")
        case .error:
            L10n.string("Erro na conexão")
        }
    }

    private var connectionColor: Color {
        switch monitor.connectionStatus {
        case .waiting:
            .gray
        case .updating:
            UsageTheme.tierWarn
        case .connected:
            UsageTheme.tierOK
        case .error:
            UsageTheme.tierCritical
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
        VStack(alignment: .leading, spacing: 16) {

            // Cabeçalho
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 17))
                    .foregroundStyle(UsageTheme.brandSpark)

                Text("Claude Usage")
                    .font(UsageTheme.bodyFont)
                    .fontWeight(.semibold)

                Spacer()

                Button {
                    NSApp.activate()
                    openWindow(id: "settings")
                } label: {
                    Image(systemName: "gearshape")
                        .foregroundStyle(UsageTheme.inkMuted)
                }
                .buttonStyle(.glass)
                .help("Ajustes")

                Button {
                    monitor.requestRefresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(UsageTheme.inkMuted)
                }
                .buttonStyle(.glass)
                .help("Atualizar dados")
            }

            Divider()

            // Última atualização
            HStack {
                Text("Última atualização")
                    .foregroundStyle(UsageTheme.inkMuted)

                Spacer()

                Text(
                    monitor.lastUpdatedAt?.formatted(
                        Date.FormatStyle(date: .omitted, time: .shortened)
                            .locale(settings.locale)
                    ) ?? L10n.string("Aguardando")
                )
                .fontWeight(.medium)
                .monospacedDigit()
            }
            .font(UsageTheme.smallFont)

            // Indicadores de utilização
            if let snapshot = monitor.snapshot {
                VStack(alignment: .leading, spacing: 20) {
                    UsageRow(
                        title: L10n.string("Sessão atual"),
                        percentage: snapshot.sessionPercentage,
                        resetsAt: snapshot.sessionResetsAt,
                        projection: sessionProjection(for: snapshot)
                    )

                    UsageRow(
                        title: L10n.string("Esta semana"),
                        percentage: snapshot.weeklyPercentage,
                        resetsAt: snapshot.weeklyResetsAt,
                        projection: weeklyProjection(for: snapshot)
                    )

                    if recentSessionSamples.count >= 2 {
                        UsageHistoryChart(samples: recentSessionSamples)
                            .padding(.top, 4)
                    }
                }
            }

            if monitor.needsLogin {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 14))

                    Text("Sua sessão no Claude expirou. Entre novamente para continuar atualizando.")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(UsageTheme.smallFont)
                .foregroundStyle(UsageTheme.warnInk)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(UsageTheme.tierWarn.opacity(0.12), in: .rect(cornerRadius: 8))
            }

            // Conexão
            Button {
                NSApp.activate()
                openWindow(id: "claude-login")
            } label: {
                Label(
                    "Conectar Claude",
                    systemImage: "person.crop.circle.badge.checkmark"
                )
                .font(UsageTheme.bodyFont)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(monitor.needsLogin ? Color(light: 0xC2590A, dark: 0xC2590A) : UsageTheme.accent)

            Divider()

            Toggle("Iniciar no login", isOn: $launchAtLogin)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .font(UsageTheme.smallFont)
                .onChange(of: launchAtLogin) { _, enabled in
                    if !LoginItemService.setEnabled(enabled) {
                        launchAtLogin = LoginItemService.isEnabled
                    }
                }

            // Rodapé
            HStack {
                Text("Claude Pro")

                Spacer()

                Circle()
                    .fill(connectionColor)
                    .frame(width: 7, height: 7)

                Text(connectionText)
            }
            .font(UsageTheme.smallFont)
            .foregroundStyle(UsageTheme.inkMuted)
        }
        .padding(20)
        .frame(width: 320)
        .environment(\.locale, settings.locale)
        .id(settings.language)
    }
}
