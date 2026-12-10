import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.openWindow) private var openWindow
    @State private var launchAtLogin = LoginItemService.isEnabled

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        return "Claude Usage \(version)"
    }

    var body: some View {
        Form {
            Section("Geral") {
                Picker("Idioma", selection: $settings.language) {
                    Text("Sistema").tag(AppLanguage.system)
                    Text("Português (Brasil)").tag(AppLanguage.portuguese)
                    Text("English").tag(AppLanguage.english)
                }

                Toggle("Iniciar no login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        if !LoginItemService.setEnabled(enabled) {
                            launchAtLogin = LoginItemService.isEnabled
                        }
                    }
            }

            Section {
                Toggle("Atalho global", isOn: $settings.hotKeyEnabled)

                LabeledContent("Abrir painel") {
                    HStack {
                        ShortcutRecorder(shortcut: $settings.hotKeyShortcut)

                        Button("Restaurar") {
                            settings.hotKeyShortcut = .default
                        }
                        .disabled(settings.hotKeyShortcut == .default)
                    }
                }
                .disabled(!settings.hotKeyEnabled)
            } header: {
                Text("Atalho de teclado")
            } footer: {
                Text("Clique no atalho e pressione a nova combinação (com ⌃, ⌥ ou ⌘). Esc cancela.")
            }

            Section("Atualização") {
                Picker("Atualizar a cada", selection: $settings.refreshInterval) {
                    ForEach(AppSettings.refreshIntervals, id: \.self) { interval in
                        Text(Self.intervalText(interval)).tag(interval)
                    }
                }

                Toggle("Notificar ao atingir limites", isOn: $settings.notificationsEnabled)
            }

            Section("Barra de menus") {
                Toggle("Mostrar percentual da sessão", isOn: $settings.showPercentageInMenuBar)
            }

            Section("Conta") {
                Button("Conectar Claude") {
                    NSApp.activate()
                    openWindow(id: "claude-login")
                }
            }

            Section {
                Text(versionText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .navigationTitle(L10n.string("Ajustes"))
    }

    static func intervalText(_ interval: TimeInterval) -> String {
        L10n.format("%lld min", Int(interval / 60))
    }
}
