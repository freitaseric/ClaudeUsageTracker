@testable import ClaudeUsageTracker
import Foundation
import Testing

@MainActor
@Suite("ClaudeUsageResponseHandler")
struct ClaudeUsageResponseHandlerTests {
    typealias HandlerError = ClaudeUsageResponseHandler.HandlerError

    // MARK: - Sucesso

    @Test
    func mapsAllFieldsOfAValidResponse() throws {
        let message = Fixtures.handlerMessage(data: Fixtures.validUsageJSON)

        let snapshot = try ClaudeUsageResponseHandler.process(message)

        #expect(snapshot.sessionPercentage == 46)
        #expect(snapshot.weeklyPercentage == 72)
        #expect(snapshot.sessionResetsAt == Fixtures.sessionResetDate)
        #expect(snapshot.weeklyResetsAt == Fixtures.weeklyResetDate)
    }

    @Test(arguments: zip(
        [45.5, 45.4, 0.0, 0.4, 0.5, 99.5, 100.0, 150.2],
        [46, 45, 0, 0, 1, 100, 100, 150]
    ))
    func roundsUtilizationToNearestInteger(utilization: Double, expected: Int) throws {
        let usage = Fixtures.usageJSON(session: utilization, weekly: utilization)
        let message = Fixtures.handlerMessage(data: usage)

        let snapshot = try ClaudeUsageResponseHandler.process(message)

        #expect(snapshot.sessionPercentage == expected)
        #expect(snapshot.weeklyPercentage == expected)
    }

    @Test
    func acceptsNullResetDates() throws {
        let usage = Fixtures.usageJSON(
            session: 10,
            weekly: 20,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        )

        let snapshot = try ClaudeUsageResponseHandler.process(
            Fixtures.handlerMessage(data: usage)
        )

        #expect(snapshot.sessionResetsAt == nil)
        #expect(snapshot.weeklyResetsAt == nil)
    }

    @Test
    func ignoresUnknownAndOptionalFields() throws {
        let usage = """
        {
            "five_hour": {
                "utilization": 12,
                "resets_at": null,
                "used_dollars": 1.5,
                "limit_dollars": 10,
                "remaining_dollars": 8.5,
                "locked_reason": null,
                "something_new": true
            },
            "seven_day": { "utilization": 34 },
            "seven_day_opus": { "utilization": 99 },
            "extra_usage": null
        }
        """

        let snapshot = try ClaudeUsageResponseHandler.process(
            Fixtures.handlerMessage(data: usage)
        )

        #expect(snapshot.sessionPercentage == 12)
        #expect(snapshot.weeklyPercentage == 34)
    }

    @Test
    func producesSnapshotWithFreshIdentityAndTimestamp() throws {
        let message = Fixtures.handlerMessage(data: Fixtures.validUsageJSON)
        let before = Date()

        let first = try ClaudeUsageResponseHandler.process(message)
        let second = try ClaudeUsageResponseHandler.process(message)

        #expect(first.id != second.id)
        #expect(first.capturedAt >= before)
        #expect(first.capturedAt <= Date())
    }

    @Test
    func ignoresNonStringErrorField() throws {
        // Só `erro` do tipo String é tratado como erro da API.
        let message = Fixtures.handlerMessage(
            data: Fixtures.validUsageJSON,
            error: 42
        )

        let snapshot = try ClaudeUsageResponseHandler.process(message)

        #expect(snapshot.sessionPercentage == 46)
    }

    // MARK: - Resposta inválida

    @Test(arguments: [
        "invalid json",
        "",
        "[]",
        #"[{"etapa":"usage"}]"#,
        #""texto""#,
        "42",
        "null",
    ])
    func rejectsPayloadsThatAreNotJSONObjects(payload: String) throws {
        let error = try #require(throws: HandlerError.self) {
            try ClaudeUsageResponseHandler.process(payload)
        }

        guard case .invalidResponse = error else {
            Issue.record("Esperado .invalidResponse, recebido \(error)")
            return
        }
    }

    // MARK: - Erro da API

    @Test
    func surfacesApiErrorMessage() throws {
        let message = Fixtures.handlerMessage(
            stage: nil,
            status: nil,
            error: "Organização Claude.ai não encontrada."
        )

        let error = try #require(throws: HandlerError.self) {
            try ClaudeUsageResponseHandler.process(message)
        }

        guard case let .apiError(text) = error else {
            Issue.record("Esperado .apiError, recebido \(error)")
            return
        }
        #expect(text == "Organização Claude.ai não encontrada.")
    }

    @Test
    func apiErrorTakesPrecedenceOverSuccessfulStatus() throws {
        let message = Fixtures.handlerMessage(
            stage: "usage",
            status: 200,
            data: Fixtures.validUsageJSON,
            error: "falhou"
        )

        let error = try #require(throws: HandlerError.self) {
            try ClaudeUsageResponseHandler.process(message)
        }

        guard case .apiError("falhou") = error else {
            Issue.record("Esperado .apiError(\"falhou\"), recebido \(error)")
            return
        }
    }

    // MARK: - Erro HTTP

    @Test(arguments: [
        ("organizations", 401),
        ("organizations", 403),
        ("usage", 429),
        ("usage", 500),
        ("usage", 201),
    ])
    func rejectsNonOkStatus(stage: String, status: Int) throws {
        let message = Fixtures.handlerMessage(
            stage: stage,
            status: status,
            data: Fixtures.validUsageJSON
        )

        let error = try #require(throws: HandlerError.self) {
            try ClaudeUsageResponseHandler.process(message)
        }

        guard case let .httpError(receivedStage, receivedStatus) = error else {
            Issue.record("Esperado .httpError, recebido \(error)")
            return
        }
        #expect(receivedStage == stage)
        #expect(receivedStatus == status)
    }

    @Test
    func missingStageAndStatusDefaultToUnknownAndZero() throws {
        let error = try #require(throws: HandlerError.self) {
            try ClaudeUsageResponseHandler.process("{}")
        }

        guard case let .httpError(stage, status) = error else {
            Issue.record("Esperado .httpError, recebido \(error)")
            return
        }
        #expect(stage == "desconhecida")
        #expect(status == 0)
    }

    @Test
    func statusEncodedAsStringIsTreatedAsZero() throws {
        let message = Fixtures.handlerMessage(
            status: "200",
            data: Fixtures.validUsageJSON
        )

        let error = try #require(throws: HandlerError.self) {
            try ClaudeUsageResponseHandler.process(message)
        }

        guard case .httpError("usage", 0) = error else {
            Issue.record("Esperado .httpError(usage, 0), recebido \(error)")
            return
        }
    }

    // MARK: - Dados ausentes

    @Test(arguments: [
        Fixtures.handlerMessage(stage: "organizations", status: 200),
        Fixtures.handlerMessage(stage: "organizations", status: 200, data: Fixtures.validUsageJSON),
        Fixtures.handlerMessage(stage: "usage", status: 200),
        Fixtures.handlerMessage(stage: "usage", status: 200, data: ["five_hour": [:]] as [String: Any]),
        Fixtures.handlerMessage(stage: "usage", status: 200, data: 123),
        Fixtures.handlerMessage(stage: nil, status: 200, data: Fixtures.validUsageJSON),
    ])
    func rejectsMessagesWithoutUsageData(message: String) throws {
        let error = try #require(throws: HandlerError.self) {
            try ClaudeUsageResponseHandler.process(message)
        }

        guard case .missingUsageData = error else {
            Issue.record("Esperado .missingUsageData, recebido \(error)")
            return
        }
    }

    // MARK: - Dados incompletos

    @Test(arguments: [
        #"{}"#,
        #"{"five_hour": null, "seven_day": {"utilization": 10}}"#,
        #"{"five_hour": {"utilization": 10}}"#,
        #"{"five_hour": {"utilization": 10}, "seven_day": null}"#,
        #"{"five_hour": {"utilization": null}, "seven_day": {"utilization": 10}}"#,
        #"{"five_hour": {"utilization": 10}, "seven_day": {"utilization": null}}"#,
        #"{"five_hour": {}, "seven_day": {}}"#,
    ])
    func rejectsIncompleteUsageData(usage: String) throws {
        let message = Fixtures.handlerMessage(data: usage)

        let error = try #require(throws: HandlerError.self) {
            try ClaudeUsageResponseHandler.process(message)
        }

        guard case .incompleteUsageData = error else {
            Issue.record("Esperado .incompleteUsageData, recebido \(error)")
            return
        }
    }

    // MARK: - Falhas de decodificação (propagadas sem embrulho)

    @Test(arguments: [
        "isto não é json",
        "[]",
        #"{"five_hour": {"utilization": "alto"}, "seven_day": {"utilization": 1}}"#,
        #"{"five_hour": {"utilization": 1, "resets_at": "amanhã"}, "seven_day": {"utilization": 1}}"#,
    ])
    func propagatesDecodingErrorForMalformedUsageBody(usage: String) {
        let message = Fixtures.handlerMessage(data: usage)

        #expect(throws: DecodingError.self) {
            try ClaudeUsageResponseHandler.process(message)
        }
    }

    @Test(arguments: [
        "2026-12-02T20:00:00.123456+00:00",
        "2026-12-02T20:00:00.000Z",
    ])
    func acceptsResetDatesWithFractionalSeconds(resetsAt: String) throws {
        let usage = Fixtures.usageJSON(
            session: 10,
            weekly: 20,
            sessionResetsAt: resetsAt
        )

        let snapshot = try ClaudeUsageResponseHandler.process(
            Fixtures.handlerMessage(data: usage)
        )

        let resetDate = try #require(snapshot.sessionResetsAt)
        #expect(abs(resetDate.timeIntervalSince(Fixtures.sessionResetDate)) < 1)
    }

    @Test
    func acceptsResetDatesWithTimezoneOffset() throws {
        let usage = Fixtures.usageJSON(
            session: 10,
            weekly: 20,
            sessionResetsAt: "2026-12-02T17:00:00-03:00",
            weeklyResetsAt: "2026-12-08T00:00:00+00:00"
        )

        let snapshot = try ClaudeUsageResponseHandler.process(
            Fixtures.handlerMessage(data: usage)
        )

        #expect(snapshot.sessionResetsAt == Fixtures.sessionResetDate)
        #expect(snapshot.weeklyResetsAt == Fixtures.weeklyResetDate)
    }
}
