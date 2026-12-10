import Combine
import SwiftData
import SwiftUI

/// Aplica as preferências que dependem de efeitos colaterais (atalho global, intervalo de atualização).
@MainActor
private final class SettingsBinder {
    private var cancellables: Set<AnyCancellable> = []

    init(settings: AppSettings, monitor: UsageMonitor) {
        settings.$hotKeyEnabled
            .combineLatest(settings.$hotKeyShortcut)
            .sink { enabled, shortcut in
                GlobalHotKey.update(shortcut: enabled ? shortcut : nil)
            }
            .store(in: &cancellables)

        settings.$refreshInterval
            .removeDuplicates()
            .sink { monitor.setRefreshInterval($0) }
            .store(in: &cancellables)
    }
}

@main
struct ClaudeUsageTrackerApp: App {
    private let modelContainer: ModelContainer

    @StateObject private var monitor: UsageMonitor
    @StateObject private var webSession: ClaudeWebSession
    @StateObject private var settings = AppSettings.shared

    private let settingsBinder: SettingsBinder?

    init() {
        let schema = Schema([
            UsageRecord.self,
        ])

        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: AppEnvironment.isUITesting
        )

        let container: ModelContainer

        do {
            container = try ModelContainer(
                for: schema,
                configurations: [configuration]
            )
        } catch {
            fatalError(
                "Não foi possível criar o banco de dados: \(error)"
            )
        }

        let monitor = UsageMonitor()

        monitor.configurePersistence(
            context: container.mainContext
        )

        modelContainer = container

        _monitor = StateObject(
            wrappedValue: monitor
        )

        _webSession = StateObject(
            wrappedValue: ClaudeWebSession(monitor: monitor)
        )

        if AppEnvironment.isUITesting {
            settingsBinder = nil
            monitor.useStubbedSnapshot(
                UsageSnapshot(
                    sessionPercentage: 42,
                    weeklyPercentage: 68,
                    sessionResetsAt: Date().addingTimeInterval(3 * 3_600),
                    weeklyResetsAt: Date().addingTimeInterval(3 * 86_400)
                )
            )
        } else {
            let notifier = UserNotificationCenterNotifier()
            notifier.requestAuthorization()
            monitor.notifier = notifier

            GlobalHotKey.register {
                MenuBarPanelOpener.toggle()
            }
            StatusItemContextMenu.install()

            settingsBinder = SettingsBinder(settings: .shared, monitor: monitor)
            monitor.startAutomaticRefresh()
        }
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environmentObject(monitor)
                .environmentObject(settings)
        } label: {
            MenuBarLabel(monitor: monitor)
        }
        .menuBarExtraStyle(.window)
        .modelContainer(modelContainer)

        Window("Conectar Claude", id: "claude-login") {
            ClaudeWebView(session: webSession)
                .frame(
                    minWidth: 900,
                    minHeight: 650
                )
                .navigationTitle(L10n.string("Conectar Claude"))
        }
        .modelContainer(modelContainer)

        Window("Ajustes", id: "settings") {
            SettingsView()
                .environmentObject(settings)
                .environment(\.locale, settings.locale)
                .id(settings.language)
        }
        .windowResizability(.contentSize)
        .modelContainer(modelContainer)
    }
}
