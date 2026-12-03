import AppKit
@testable import ClaudeUsageTracker
import SwiftUI
import Testing

@MainActor
@Suite("Views")
struct ViewTests {
    private func fittingSize(of view: some View) -> NSSize {
        let hosting = NSHostingView(rootView: view)
        hosting.layoutSubtreeIfNeeded()
        return hosting.fittingSize
    }

    private func makeSnapshot() -> UsageSnapshot {
        UsageSnapshot(
            sessionPercentage: 40,
            weeklyPercentage: 80,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        )
    }

    // MARK: - UsageRow

    @Test(arguments: [0, 1, 50, 99, 100, 150, -10])
    func usageRowRendersAnyPercentage(percentage: Int) throws {
        let row = UsageRow(title: "Sessão atual", percentage: percentage, resetsAt: nil)
            .frame(width: 280)

        let renderer = ImageRenderer(content: row)
        let image = try #require(renderer.nsImage)

        #expect(image.size.width == 280)
        #expect(image.size.height > 0)
    }

    @Test
    func usageRowStoresItsInputs() {
        let row = UsageRow(title: "Esta semana", percentage: 72, resetsAt: Date(timeIntervalSince1970: 1_000))

        #expect(row.title == "Esta semana")
        #expect(row.percentage == 72)
        #expect(row.resetsAt == Date(timeIntervalSince1970: 1_000))
    }

    // MARK: - ContentView

    @Test(arguments: [
        ConnectionStatus.waiting,
        .updating,
        .connected,
        .error,
    ])
    func contentViewHasFixedWidthInEveryStatus(status: ConnectionStatus) {
        let monitor = UsageMonitor()
        switch status {
        case .waiting: break
        case .updating: monitor.requestRefresh()
        case .connected: monitor.updateUsage(with: makeSnapshot())
        case .error: monitor.reportError()
        }
        #expect(monitor.connectionStatus == status)

        let size = fittingSize(of: ContentView().environmentObject(monitor))

        #expect(size.width == 320)
        #expect(size.height > 0)
    }

    @Test
    func contentViewGrowsWhenUsageIsAvailable() {
        let emptyMonitor = UsageMonitor()
        let filledMonitor = UsageMonitor()
        filledMonitor.updateUsage(with: makeSnapshot())

        let emptySize = fittingSize(of: ContentView().environmentObject(emptyMonitor))
        let filledSize = fittingSize(of: ContentView().environmentObject(filledMonitor))

        #expect(filledSize.height > emptySize.height)
    }

    @Test
    func contentViewRendersToAnImage() throws {
        let monitor = UsageMonitor()
        monitor.updateUsage(with: makeSnapshot())

        let renderer = ImageRenderer(content: ContentView().environmentObject(monitor))
        let image = try #require(renderer.nsImage)

        #expect(image.size.width == 320)
    }
}
