import SwiftData
import SwiftUI

@main
struct ClaudeUsageTrackerApp: App {
    private let modelContainer: ModelContainer

    @StateObject private var monitor: UsageMonitor
    @StateObject private var webSession: ClaudeWebSession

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

            monitor.startAutomaticRefresh()
        }
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environmentObject(monitor)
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
        }
        .modelContainer(modelContainer)
    }
}
