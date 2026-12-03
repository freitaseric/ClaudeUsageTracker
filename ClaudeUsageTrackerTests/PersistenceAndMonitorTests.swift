@testable import ClaudeUsageTracker
import Combine
import Foundation
import SwiftData
import Testing

@MainActor
@Suite("UsageRecordRepository")
struct UsageRecordRepositoryTests {
    @Test
    func copiesEverySnapshotFieldIntoTheRecord() throws {
        let container = try makeInMemoryContainer()
        let repository = UsageRecordRepository(modelContext: container.mainContext)
        let snapshot = UsageSnapshot(
            sessionPercentage: 33,
            weeklyPercentage: 66,
            sessionResetsAt: Fixtures.sessionResetDate,
            weeklyResetsAt: Fixtures.weeklyResetDate
        )

        try repository.save(snapshot)

        let record = try #require(
            try container.mainContext.fetch(FetchDescriptor<UsageRecord>()).first
        )
        #expect(record.capturedAt == snapshot.capturedAt)
        #expect(record.sessionPercentage == 33)
        #expect(record.weeklyPercentage == 66)
        #expect(record.sessionResetsAt == Fixtures.sessionResetDate)
        #expect(record.weeklyResetsAt == Fixtures.weeklyResetDate)
    }

    @Test
    func appendsOneRecordPerSave() throws {
        let container = try makeInMemoryContainer()
        let repository = UsageRecordRepository(modelContext: container.mainContext)

        for value in 1 ... 5 {
            try repository.save(UsageSnapshot(
                sessionPercentage: value,
                weeklyPercentage: value * 10,
                sessionResetsAt: nil,
                weeklyResetsAt: nil
            ))
        }

        let records = try container.mainContext.fetch(
            FetchDescriptor<UsageRecord>(sortBy: [SortDescriptor(\.capturedAt)])
        )
        #expect(records.map(\.sessionPercentage) == [1, 2, 3, 4, 5])
        #expect(records.map(\.weeklyPercentage) == [10, 20, 30, 40, 50])
    }

    @Test
    func savingTheSameSnapshotTwiceCreatesTwoRecords() throws {
        let container = try makeInMemoryContainer()
        let repository = UsageRecordRepository(modelContext: container.mainContext)
        let snapshot = UsageSnapshot(
            sessionPercentage: 1,
            weeklyPercentage: 2,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        )

        try repository.save(snapshot)
        try repository.save(snapshot)

        #expect(try container.mainContext.fetchCount(FetchDescriptor<UsageRecord>()) == 2)
    }

    @Test
    func persistsChangesSoTheyAreVisibleFromANewContext() throws {
        let container = try makeInMemoryContainer()
        let repository = UsageRecordRepository(modelContext: container.mainContext)

        try repository.save(UsageSnapshot(
            sessionPercentage: 7,
            weeklyPercentage: 8,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        ))

        #expect(container.mainContext.hasChanges == false)

        let otherContext = ModelContext(container)
        let records = try otherContext.fetch(FetchDescriptor<UsageRecord>())
        #expect(records.count == 1)
        #expect(records.first?.sessionPercentage == 7)
    }
}

@MainActor
@Suite("UsageMonitor")
struct UsageMonitorTests {
    private func makeSnapshot(_ session: Int = 10, _ weekly: Int = 20) -> UsageSnapshot {
        UsageSnapshot(
            sessionPercentage: session,
            weeklyPercentage: weekly,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        )
    }

    @Test
    func startsWaitingWithoutData() {
        let monitor = UsageMonitor()

        #expect(monitor.snapshot == nil)
        #expect(monitor.lastUpdatedAt == nil)
        #expect(monitor.connectionStatus == .waiting)
    }

    @Test
    func updateUsagePublishesSnapshotAndMarksConnected() {
        let monitor = UsageMonitor()
        let snapshot = makeSnapshot(42, 84)
        let before = Date()

        monitor.updateUsage(with: snapshot)

        #expect(monitor.snapshot?.id == snapshot.id)
        #expect(monitor.snapshot?.sessionPercentage == 42)
        #expect(monitor.snapshot?.weeklyPercentage == 84)
        #expect(monitor.connectionStatus == .connected)
        let lastUpdatedAt = monitor.lastUpdatedAt ?? .distantPast
        #expect(lastUpdatedAt >= before)
        #expect(lastUpdatedAt <= Date())
    }

    @Test
    func updateUsageWithoutPersistenceStillUpdatesState() {
        let monitor = UsageMonitor()

        monitor.updateUsage(with: makeSnapshot())
        monitor.updateUsage(with: makeSnapshot(11, 21))

        #expect(monitor.snapshot?.sessionPercentage == 11)
        #expect(monitor.connectionStatus == .connected)
    }

    @Test
    func updateUsagePersistsEachSnapshotWhenConfigured() throws {
        let container = try makeInMemoryContainer()
        let monitor = UsageMonitor()
        monitor.configurePersistence(context: container.mainContext)

        monitor.updateUsage(with: makeSnapshot(1, 2))
        monitor.updateUsage(with: makeSnapshot(3, 4))

        let records = try container.mainContext.fetch(
            FetchDescriptor<UsageRecord>(sortBy: [SortDescriptor(\.capturedAt)])
        )
        #expect(records.map(\.sessionPercentage) == [1, 3])
        #expect(records.map(\.weeklyPercentage) == [2, 4])
    }

    @Test
    func configurePersistenceKeepsTheFirstContext() throws {
        let first = try makeInMemoryContainer()
        let second = try makeInMemoryContainer()
        let monitor = UsageMonitor()

        monitor.configurePersistence(context: first.mainContext)
        monitor.configurePersistence(context: second.mainContext)
        monitor.updateUsage(with: makeSnapshot())

        #expect(try first.mainContext.fetchCount(FetchDescriptor<UsageRecord>()) == 1)
        #expect(try second.mainContext.fetchCount(FetchDescriptor<UsageRecord>()) == 0)
    }

    @Test
    func requestRefreshMarksUpdatingAndChangesRequestID() {
        let monitor = UsageMonitor()
        let originalID = monitor.refreshRequestID

        monitor.requestRefresh()

        #expect(monitor.connectionStatus == .updating)
        #expect(monitor.refreshRequestID != originalID)
    }

    @Test
    func everyRefreshRequestEmitsANewID() {
        let monitor = UsageMonitor()
        var received: [UUID] = []
        let cancellable = monitor.$refreshRequestID
            .dropFirst()
            .sink { received.append($0) }

        monitor.requestRefresh()
        monitor.requestRefresh()
        monitor.requestRefresh()

        #expect(received.count == 3)
        #expect(Set(received).count == 3)
        #expect(received.last == monitor.refreshRequestID)
        cancellable.cancel()
    }

    @Test
    func reportErrorMarksError() {
        let monitor = UsageMonitor()

        monitor.reportError()

        #expect(monitor.connectionStatus == .error)
    }

    @Test
    func reportErrorKeepsLastKnownData() {
        let monitor = UsageMonitor()
        let snapshot = makeSnapshot(50, 60)
        monitor.updateUsage(with: snapshot)
        let lastUpdatedAt = monitor.lastUpdatedAt

        monitor.reportError()

        #expect(monitor.connectionStatus == .error)
        #expect(monitor.snapshot?.id == snapshot.id)
        #expect(monitor.lastUpdatedAt == lastUpdatedAt)
    }

    @Test
    func fullStatusLifecycle() {
        let monitor = UsageMonitor()
        var statuses: [ConnectionStatus] = []
        let cancellable = monitor.$connectionStatus.sink { statuses.append($0) }

        monitor.requestRefresh()
        monitor.updateUsage(with: makeSnapshot())
        monitor.requestRefresh()
        monitor.reportError()
        monitor.requestRefresh()
        monitor.updateUsage(with: makeSnapshot())

        #expect(statuses == [.waiting, .updating, .connected, .updating, .error, .updating, .connected])
        cancellable.cancel()
    }

    @Test
    func requestRefreshDoesNotClearExistingSnapshot() {
        let monitor = UsageMonitor()
        let snapshot = makeSnapshot()
        monitor.updateUsage(with: snapshot)

        monitor.requestRefresh()

        #expect(monitor.snapshot?.id == snapshot.id)
    }

    @Test
    func automaticRefreshCanBeStartedAndStoppedRepeatedly() {
        let monitor = UsageMonitor()
        let originalID = monitor.refreshRequestID

        monitor.startAutomaticRefresh()
        monitor.startAutomaticRefresh()
        monitor.stopAutomaticRefresh()
        monitor.stopAutomaticRefresh()
        monitor.startAutomaticRefresh()
        monitor.stopAutomaticRefresh()

        // O intervalo padrão (300 s) não dispara nada imediatamente.
        #expect(monitor.refreshRequestID == originalID)
        #expect(monitor.connectionStatus == .waiting)
    }
}

@MainActor
@Suite("UsageRefreshScheduler", .serialized)
struct UsageRefreshSchedulerTests {
    private let interval: TimeInterval = 0.05

    @Test
    func doesNotFireImmediately() async {
        let scheduler = UsageRefreshScheduler(interval: 10)
        var count = 0

        scheduler.start { count += 1 }
        await sleep(.milliseconds(100))

        #expect(count == 0)
        scheduler.stop()
    }

    @Test
    func firesRepeatedlyAtTheInterval() async {
        let scheduler = UsageRefreshScheduler(interval: interval)
        var count = 0

        scheduler.start { count += 1 }
        let firedRepeatedly = await waitUntil(timeout: .seconds(3)) { count >= 3 }

        #expect(firedRepeatedly)
        scheduler.stop()
    }

    @Test
    func stopHaltsFurtherFiring() async {
        let scheduler = UsageRefreshScheduler(interval: interval)
        var count = 0

        scheduler.start { count += 1 }
        await waitUntil(timeout: .seconds(3)) { count >= 1 }
        scheduler.stop()

        // Drena um disparo que já possa estar enfileirado no MainActor.
        await sleep(.milliseconds(100))
        let countAfterStop = count
        await sleep(.milliseconds(300))

        #expect(count == countAfterStop)
    }

    @Test
    func startingTwiceKeepsASingleTimer() async {
        let scheduler = UsageRefreshScheduler(interval: interval)
        var firstCount = 0
        var secondCount = 0

        scheduler.start { firstCount += 1 }
        scheduler.start { secondCount += 1 }
        await waitUntil(timeout: .seconds(3)) { firstCount >= 2 }

        // Uma única chamada a stop deve bastar: nenhum timer “órfão” continua rodando.
        scheduler.stop()
        await sleep(.milliseconds(100))
        let countAfterStop = firstCount
        await sleep(.milliseconds(300))

        #expect(secondCount == 0)
        #expect(firstCount == countAfterStop)
    }

    @Test
    func canBeRestartedWithANewActionAfterStop() async {
        let scheduler = UsageRefreshScheduler(interval: interval)
        var firstCount = 0
        var secondCount = 0

        scheduler.start { firstCount += 1 }
        await waitUntil(timeout: .seconds(3)) { firstCount >= 1 }
        scheduler.stop()
        await sleep(.milliseconds(100))
        let firstCountAfterStop = firstCount

        scheduler.start { secondCount += 1 }
        let restarted = await waitUntil(timeout: .seconds(3)) { secondCount >= 2 }
        scheduler.stop()

        #expect(restarted)
        #expect(firstCount == firstCountAfterStop)
    }

    @Test
    func stopWithoutStartIsHarmless() {
        let scheduler = UsageRefreshScheduler(interval: interval)

        scheduler.stop()
        scheduler.stop()
    }

    @Test
    func deallocationInvalidatesTheTimer() async {
        var count = 0
        weak var weakScheduler: UsageRefreshScheduler?

        do {
            let scheduler = UsageRefreshScheduler(interval: interval)
            weakScheduler = scheduler
            scheduler.start { count += 1 }
        }

        #expect(weakScheduler == nil)

        await sleep(.milliseconds(100))
        let countAfterRelease = count
        await sleep(.milliseconds(300))

        #expect(count == countAfterRelease)
    }

    @Test
    func defaultIntervalDoesNotFireQuickly() async {
        // O intervalo padrão (300 s) é privado; só dá para verificar que não dispara logo.
        let scheduler = UsageRefreshScheduler()
        var count = 0

        scheduler.start { count += 1 }
        await sleep(.milliseconds(200))
        scheduler.stop()

        #expect(count == 0)
    }
}
