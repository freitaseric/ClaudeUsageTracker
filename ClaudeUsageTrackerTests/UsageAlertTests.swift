@testable import ClaudeUsageTracker
import Foundation
import Testing

@Suite("UsageAlertPolicy")
struct UsageAlertPolicyTests {
    private func snapshot(_ session: Int, _ weekly: Int = 10) -> UsageSnapshot {
        UsageSnapshot(
            sessionPercentage: session,
            weeklyPercentage: weekly,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        )
    }

    @Test func noAlertsOnFirstReading() {
        #expect(UsageAlertPolicy.alerts(previous: nil, current: snapshot(99, 99)).isEmpty)
    }

    @Test func crossing80() {
        let alerts = UsageAlertPolicy.alerts(previous: snapshot(75), current: snapshot(82))
        #expect(alerts == [.sessionThreshold(80)])
    }

    @Test func jumpingPast95ReportsOnlyHighestThreshold() {
        let alerts = UsageAlertPolicy.alerts(previous: snapshot(70), current: snapshot(97))
        #expect(alerts == [.sessionThreshold(95)])
    }

    @Test func staysAboveThresholdWithoutRepeating() {
        #expect(UsageAlertPolicy.alerts(previous: snapshot(85), current: snapshot(90)).isEmpty)
    }

    @Test func weeklyThreshold() {
        let alerts = UsageAlertPolicy.alerts(previous: snapshot(10, 79), current: snapshot(10, 80))
        #expect(alerts == [.weeklyThreshold(80)])
    }

    @Test func sessionResetWhenPercentageDrops() {
        let alerts = UsageAlertPolicy.alerts(previous: snapshot(90), current: snapshot(0))
        #expect(alerts == [.sessionReset])
    }

    @Test func idPerAlertIsUnique() {
        let all: [UsageAlert] = [.sessionThreshold(80), .sessionThreshold(95), .weeklyThreshold(80), .weeklyThreshold(95), .sessionReset]
        #expect(Set(all.map(\.identifier)).count == all.count)
    }
}

@MainActor
@Suite("UsageMonitor notifications and history")
struct UsageMonitorExtrasTests {
    final class SpyNotifier: UsageNotifying {
        var delivered: [UsageAlert] = []
        func requestAuthorization() {}
        func deliver(_ alert: UsageAlert) { delivered.append(alert) }
    }

    private func snapshot(_ session: Int) -> UsageSnapshot {
        UsageSnapshot(sessionPercentage: session, weeklyPercentage: 5, sessionResetsAt: nil, weeklyResetsAt: nil)
    }

    @Test func monitorDeliversAlertsOnCrossing() {
        let monitor = UsageMonitor()
        let spy = SpyNotifier()
        monitor.notifier = spy

        monitor.updateUsage(with: snapshot(70))
        monitor.updateUsage(with: snapshot(85))
        monitor.updateUsage(with: snapshot(0))

        #expect(spy.delivered == [.sessionThreshold(80), .sessionReset])
    }

    @Test func historyAccumulatesSamples() {
        let monitor = UsageMonitor()
        monitor.updateUsage(with: snapshot(10))
        monitor.updateUsage(with: snapshot(20))
        #expect(monitor.history.map(\.session) == [10, 20])
    }

    @Test func authExpiredSetsFlagAndRecoversOnNewData() {
        let monitor = UsageMonitor()
        monitor.reportAuthExpired()
        #expect(monitor.needsLogin)
        #expect(monitor.connectionStatus == .error)

        monitor.updateUsage(with: snapshot(1))
        #expect(!monitor.needsLogin)
        #expect(monitor.connectionStatus == .connected)
    }

    @Test func stubbedSnapshotIgnoresErrorsAndRefreshesOffline() {
        let monitor = UsageMonitor()
        monitor.useStubbedSnapshot(snapshot(42))
        monitor.reportError()
        monitor.requestRefresh()
        #expect(monitor.connectionStatus == .connected)
        #expect(monitor.snapshot?.sessionPercentage == 42)
    }
}
