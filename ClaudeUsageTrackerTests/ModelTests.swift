@testable import ClaudeUsageTracker
import Foundation
import Testing

@MainActor
@Suite("ClaudeUsageResponse")
struct ClaudeUsageResponseTests {
    @Test
    func decodesEveryField() throws {
        let json = """
        {
            "five_hour": {
                "utilization": 45.6,
                "resets_at": "2026-12-02T20:00:00Z",
                "used_dollars": 1.25,
                "limit_dollars": 20,
                "remaining_dollars": 18.75,
                "locked_reason": "limit_reached"
            },
            "seven_day": {
                "utilization": 72.3,
                "resets_at": "2026-12-08T00:00:00Z"
            }
        }
        """

        let response = try ClaudeUsageResponse.decode(from: Data(json.utf8))
        let fiveHour = try #require(response.fiveHour)
        let sevenDay = try #require(response.sevenDay)

        #expect(fiveHour.utilization == 45.6)
        #expect(fiveHour.resetsAt == Fixtures.sessionResetDate)
        #expect(fiveHour.usedDollars == 1.25)
        #expect(fiveHour.limitDollars == 20)
        #expect(fiveHour.remainingDollars == 18.75)
        #expect(fiveHour.lockedReason == "limit_reached")

        #expect(sevenDay.utilization == 72.3)
        #expect(sevenDay.resetsAt == Fixtures.weeklyResetDate)
        #expect(sevenDay.usedDollars == nil)
        #expect(sevenDay.limitDollars == nil)
        #expect(sevenDay.remainingDollars == nil)
        #expect(sevenDay.lockedReason == nil)
    }

    @Test
    func decodesEmptyObjectAsAllNil() throws {
        let response = try ClaudeUsageResponse.decode(from: Data("{}".utf8))

        #expect(response.fiveHour == nil)
        #expect(response.sevenDay == nil)
    }

    @Test
    func decodesExplicitNulls() throws {
        let json = #"{"five_hour": null, "seven_day": {"utilization": null, "resets_at": null}}"#

        let response = try ClaudeUsageResponse.decode(from: Data(json.utf8))

        #expect(response.fiveHour == nil)
        #expect(response.sevenDay != nil)
        #expect(response.sevenDay?.utilization == nil)
        #expect(response.sevenDay?.resetsAt == nil)
    }

    @Test
    func usesSnakeCaseKeysOnly() throws {
        // Chaves em camelCase não são reconhecidas.
        let json = #"{"fiveHour": {"utilization": 1}, "sevenDay": {"utilization": 2}}"#

        let response = try ClaudeUsageResponse.decode(from: Data(json.utf8))

        #expect(response.fiveHour == nil)
        #expect(response.sevenDay == nil)
    }

    @Test(arguments: [
        "",
        "null",
        "[]",
        #"{"five_hour": "x"}"#,
        #"{"five_hour": {"utilization": "50%"}}"#,
        #"{"five_hour": {"resets_at": 1764705600}}"#,
        #"{"five_hour": {"resets_at": "02/12/2026"}}"#,
        #"{"five_hour": {"resets_at": "2026-12-02"}}"#,
    ])
    func throwsForMalformedPayloads(json: String) {
        #expect(throws: (any Error).self) {
            try ClaudeUsageResponse.decode(from: Data(json.utf8))
        }
    }
}

@MainActor
@Suite("UsageSnapshot")
struct UsageSnapshotTests {
    @Test
    func storesProvidedValues() {
        let snapshot = UsageSnapshot(
            sessionPercentage: 12,
            weeklyPercentage: 34,
            sessionResetsAt: Fixtures.sessionResetDate,
            weeklyResetsAt: Fixtures.weeklyResetDate
        )

        #expect(snapshot.sessionPercentage == 12)
        #expect(snapshot.weeklyPercentage == 34)
        #expect(snapshot.sessionResetsAt == Fixtures.sessionResetDate)
        #expect(snapshot.weeklyResetsAt == Fixtures.weeklyResetDate)
    }

    @Test
    func setsCaptureDateToNow() {
        let before = Date()
        let snapshot = UsageSnapshot(
            sessionPercentage: 0,
            weeklyPercentage: 0,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        )
        let after = Date()

        #expect(snapshot.capturedAt >= before)
        #expect(snapshot.capturedAt <= after)
    }

    @Test
    func generatesUniqueIdentifiers() {
        let ids = (0 ..< 100).map { _ in
            UsageSnapshot(
                sessionPercentage: 1,
                weeklyPercentage: 1,
                sessionResetsAt: nil,
                weeklyResetsAt: nil
            ).id
        }

        #expect(Set(ids).count == ids.count)
    }
}

@MainActor
@Suite("UsageRecord")
struct UsageRecordTests {
    @Test
    func storesProvidedValues() {
        let capturedAt = Date(timeIntervalSince1970: 1000)

        let record = UsageRecord(
            capturedAt: capturedAt,
            sessionPercentage: 10,
            weeklyPercentage: 20,
            sessionResetsAt: Fixtures.sessionResetDate,
            weeklyResetsAt: Fixtures.weeklyResetDate
        )

        #expect(record.capturedAt == capturedAt)
        #expect(record.sessionPercentage == 10)
        #expect(record.weeklyPercentage == 20)
        #expect(record.sessionResetsAt == Fixtures.sessionResetDate)
        #expect(record.weeklyResetsAt == Fixtures.weeklyResetDate)
    }

    @Test
    func defaultsCaptureDateToNow() {
        let before = Date()
        let record = UsageRecord(
            sessionPercentage: 0,
            weeklyPercentage: 0,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        )

        #expect(record.capturedAt >= before)
        #expect(record.capturedAt <= Date())
        #expect(record.sessionResetsAt == nil)
        #expect(record.weeklyResetsAt == nil)
    }
}
