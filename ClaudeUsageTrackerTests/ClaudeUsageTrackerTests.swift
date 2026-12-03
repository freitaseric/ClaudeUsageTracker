
@testable import ClaudeUsageTracker
import Foundation
import SwiftData
import Testing

struct ClaudeUsageTrackerTests {
    @Test
    func processesValidUsageResponse() throws {
        let usageJSON = """
        {
            "five_hour": {
                "utilization": 45.6,
                "resets_at": "2026-12-02T20:00:00Z"
            },
            "seven_day": {
                "utilization": 72.3,
                "resets_at": "2026-12-08T00:00:00Z"
            }
        }
        """

        let responseString = makeResponse(
            stage: "usage",
            status: 200,
            data: usageJSON
        )

        let snapshot = try ClaudeUsageResponseHandler.process(
            responseString
        )

        #expect(snapshot.sessionPercentage == 46)
        #expect(snapshot.weeklyPercentage == 72)
    }

    @Test
    func rejectsInvalidResponse() {
        #expect(throws: ClaudeUsageResponseHandler.HandlerError.self) {
            try ClaudeUsageResponseHandler.process("invalid json")
        }
    }

    @Test
    func rejectsHttpError() {
        let response = makeResponse(
            stage: "organizations",
            status: 403
        )

        #expect(throws: ClaudeUsageResponseHandler.HandlerError.self) {
            try ClaudeUsageResponseHandler.process(response)
        }
    }

    @Test
    func rejectsMissingUsageData() {
        let response = makeResponse(
            stage: "organizations",
            status: 200
        )

        #expect(throws: ClaudeUsageResponseHandler.HandlerError.self) {
            try ClaudeUsageResponseHandler.process(response)
        }
    }

    @Test
    func rejectsApiError() {
        let response = """
        {
            "erro": "Organização Claude.ai não encontrada."
        }
        """

        #expect(throws: ClaudeUsageResponseHandler.HandlerError.self) {
            try ClaudeUsageResponseHandler.process(response)
        }
    }

    @MainActor
    @Test
    func savesUsageRecord() throws {
        let schema = Schema([
            UsageRecord.self,
        ])

        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true
        )

        let container = try ModelContainer(
            for: schema,
            configurations: [configuration]
        )

        let repository = UsageRecordRepository(
            modelContext: container.mainContext
        )

        let snapshot = UsageSnapshot(
            sessionPercentage: 45,
            weeklyPercentage: 72,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        )

        try repository.save(snapshot)

        let records = try container.mainContext.fetch(
            FetchDescriptor<UsageRecord>()
        )

        #expect(records.count == 1)
        #expect(records.first?.sessionPercentage == 45)
        #expect(records.first?.weeklyPercentage == 72)
    }

    private func makeResponse(
        stage: String,
        status: Int,
        data: String? = nil
    ) -> String {
        var response: [String: Any] = [
            "etapa": stage,
            "status": status,
        ]

        if let data {
            response["data"] = data
        }

        let json = try! JSONSerialization.data(
            withJSONObject: response
        )

        return String(decoding: json, as: UTF8.self)
    }
}
