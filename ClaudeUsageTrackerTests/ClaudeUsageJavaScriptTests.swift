@testable import ClaudeUsageTracker
import Foundation
import Testing
import WebKit

/// Executa `ClaudeUsageJavaScript.refresh` em um WKWebView local com `fetch` falso.
@MainActor
@Suite("ClaudeUsageJavaScript", .serialized)
struct ClaudeUsageJavaScriptTests {
    // MARK: - Helpers

    private func makeHarness(fetch: String = FakeFetch.script()) async throws -> JavaScriptHarness {
        let harness = JavaScriptHarness()
        try await harness.loadBlankPage()
        _ = try await harness.evaluate(fetch)
        return harness
    }

    private func runRefreshAndDecodeFirstMessage(
        _ harness: JavaScriptHarness
    ) async throws -> [String: Any] {
        let result = try await harness.evaluate(ClaudeUsageJavaScript.refresh)
        #expect(result as? Bool == true)

        let received = await harness.waitForMessages(1)
        try #require(received, "Nenhuma mensagem recebida do JavaScript")

        let body = try #require(harness.spy.bodies.first as? String)
        let json = try JSONSerialization.jsonObject(with: Data(body.utf8))
        return try #require(json as? [String: Any])
    }

    private func fetchCalls(_ harness: JavaScriptHarness) async throws -> [[String: Any]] {
        let json = try await harness.evaluate("JSON.stringify(window.__fetchCalls)") as? String
        let data = Data((json ?? "[]").utf8)
        return try JSONSerialization.jsonObject(with: data) as? [[String: Any]] ?? []
    }

    private func isRunningFlagSet(_ harness: JavaScriptHarness) async throws -> Bool {
        try await harness.evaluate("window.claudeUsageRefreshRunning === true") as? Bool ?? false
    }

    // MARK: - Conteúdo estático

    @Test
    func scriptTargetsTheExpectedHandlerAndEndpoints() {
        let script = ClaudeUsageJavaScript.refresh

        #expect(script.contains("window.webkit.messageHandlers.organizations.postMessage"))
        #expect(script.contains("'/api/organizations'"))
        #expect(script.contains("/usage"))
        #expect(script.contains("credentials: 'include'"))
        #expect(script.contains("window.claudeUsageRefreshRunning"))
    }

    @Test
    func scriptEndsWithASerializableValue() {
        // evaluateJavaScript falha se o último valor não for serializável.
        let trimmed = ClaudeUsageJavaScript.refresh
            .trimmingCharacters(in: .whitespacesAndNewlines)

        #expect(trimmed.hasSuffix("true;"))
    }

    // MARK: - Fluxo de sucesso

    @Test
    func postsUsagePayloadOnSuccess() async throws {
        let harness = try await makeHarness()

        let message = try await runRefreshAndDecodeFirstMessage(harness)

        #expect(message["etapa"] as? String == "usage")
        #expect(message["status"] as? Int == 200)
        #expect(message["data"] as? String == Fixtures.validUsageJSON)
        #expect(message["erro"] == nil)
    }

    @Test
    func requestsOrganizationsThenUsageWithCredentials() async throws {
        let harness = try await makeHarness()

        _ = try await runRefreshAndDecodeFirstMessage(harness)
        let calls = try await fetchCalls(harness)

        #expect(calls.count == 2)
        #expect(calls.first?["url"] as? String == "/api/organizations")
        #expect(calls.last?["url"] as? String == "/api/organizations/org-123/usage")

        for call in calls {
            let options = call["options"] as? [String: Any]
            let headers = options?["headers"] as? [String: Any]
            #expect(options?["method"] as? String == "GET")
            #expect(options?["credentials"] as? String == "include")
            #expect(headers?["Accept"] as? String == "application/json")
        }
    }

    @Test
    func picksTheFirstOrganizationWithChatCapability() async throws {
        let organizations = """
        [
            {"uuid": "api-only", "capabilities": ["api"]},
            {"uuid": "no-capabilities"},
            {"uuid": "broken", "capabilities": "chat"},
            {"uuid": "chat-org", "capabilities": ["api", "chat"]},
            {"uuid": "second-chat-org", "capabilities": ["chat"]}
        ]
        """
        let harness = try await makeHarness(fetch: FakeFetch.script(organizationsBody: organizations))

        _ = try await runRefreshAndDecodeFirstMessage(harness)
        let calls = try await fetchCalls(harness)

        #expect(calls.last?["url"] as? String == "/api/organizations/chat-org/usage")
    }

    @Test
    func percentEncodesTheOrganizationUUID() async throws {
        let organizations = #"[{"uuid": "a b/c?d", "capabilities": ["chat"]}]"#
        let harness = try await makeHarness(fetch: FakeFetch.script(organizationsBody: organizations))

        _ = try await runRefreshAndDecodeFirstMessage(harness)
        let calls = try await fetchCalls(harness)

        #expect(calls.last?["url"] as? String == "/api/organizations/a%20b%2Fc%3Fd/usage")
    }

    @Test(arguments: [401, 429, 500])
    func forwardsUsageStatusAndBodyEvenWhenNotOk(status: Int) async throws {
        let harness = try await makeHarness(
            fetch: FakeFetch.script(usageStatus: status, usageBody: #"{"error":"x"}"#)
        )

        let message = try await runRefreshAndDecodeFirstMessage(harness)

        #expect(message["etapa"] as? String == "usage")
        #expect(message["status"] as? Int == status)
        #expect(message["data"] as? String == #"{"error":"x"}"#)
    }

    // MARK: - Falhas tratadas

    @Test(arguments: [401, 403, 500])
    func reportsOrganizationsHttpFailure(status: Int) async throws {
        let harness = try await makeHarness(fetch: FakeFetch.script(organizationsStatus: status))

        let message = try await runRefreshAndDecodeFirstMessage(harness)
        let calls = try await fetchCalls(harness)

        #expect(message["etapa"] as? String == "organizations")
        #expect(message["status"] as? Int == status)
        #expect(message["data"] == nil)
        #expect(calls.count == 1)
    }

    @Test(arguments: [
        #"{"uuid": "org"}"#,
        "null",
        #""texto""#,
    ])
    func reportsNonArrayOrganizations(body: String) async throws {
        let harness = try await makeHarness(fetch: FakeFetch.script(organizationsBody: body))

        let message = try await runRefreshAndDecodeFirstMessage(harness)

        #expect(message["erro"] as? String == "Resposta de organizações inválida.")
    }

    @Test(arguments: [
        "[]",
        #"[{"uuid": "api", "capabilities": ["api"]}]"#,
        #"[{"capabilities": ["chat"]}]"#,
        #"[{"uuid": "", "capabilities": ["chat"]}]"#,
    ])
    func reportsMissingChatOrganization(body: String) async throws {
        let harness = try await makeHarness(fetch: FakeFetch.script(organizationsBody: body))

        let message = try await runRefreshAndDecodeFirstMessage(harness)
        let calls = try await fetchCalls(harness)

        #expect(message["erro"] as? String == "Organização Claude.ai não encontrada.")
        #expect(calls.count == 1)
    }

    @Test
    func clearsRunningFlagAfterCompletion() async throws {
        let harness = try await makeHarness()

        _ = try await runRefreshAndDecodeFirstMessage(harness)
        // O `finally` roda depois do postMessage; damos um instante para ele.
        await sleep(.milliseconds(50))

        #expect(try await isRunningFlagSet(harness) == false)
    }

    @Test
    func canRunAgainAfterCompletion() async throws {
        let harness = try await makeHarness()

        _ = try await runRefreshAndDecodeFirstMessage(harness)
        await sleep(.milliseconds(50))
        _ = try await harness.evaluate(ClaudeUsageJavaScript.refresh)

        #expect(await harness.waitForMessages(2))
    }

    @Test
    func skipsWhenARefreshIsAlreadyRunning() async throws {
        let harness = try await makeHarness()
        _ = try await harness.evaluate("window.claudeUsageRefreshRunning = true; true;")

        let result = try await harness.evaluate(ClaudeUsageJavaScript.refresh)
        await sleep(.milliseconds(300))

        #expect(result as? Bool == true)
        #expect(harness.spy.messages.isEmpty)
        #expect(try await fetchCalls(harness).isEmpty)
        #expect(try await isRunningFlagSet(harness) == true)
    }

    @Test
    func concurrentInvocationsOnlyFetchOnce() async throws {
        let harness = try await makeHarness()

        _ = try await harness.evaluate(ClaudeUsageJavaScript.refresh + "\n" + ClaudeUsageJavaScript.refresh)
        #expect(await harness.waitForMessages(1))
        await sleep(.milliseconds(300))

        #expect(harness.spy.messages.count == 1)
        #expect(try await fetchCalls(harness).count == 2)
    }

    // MARK: - Bug conhecido: exceções não geram mensagem

    // `enviarResultado` é declarado com `const` dentro do `try`, então não existe no `catch`.
    // Qualquer exceção (falha de rede, JSON inválido) vira um ReferenceError e nenhuma
    // mensagem chega ao app: o monitor fica preso em `.updating`.

    @Test
    func networkFailurePostsNoMessage() async throws {
        let harness = try await makeHarness(fetch: FakeFetch.script(throwing: "Failed to fetch"))

        _ = try await harness.evaluate(ClaudeUsageJavaScript.refresh)
        let received = await harness.waitForMessages(1, timeout: .milliseconds(500))

        #expect(received == false)
        #expect(try await isRunningFlagSet(harness) == false)
    }

    @Test
    func invalidOrganizationsJSONPostsNoMessage() async throws {
        let harness = try await makeHarness(fetch: FakeFetch.script(organizationsBody: "<html>Cloudflare</html>"))

        _ = try await harness.evaluate(ClaudeUsageJavaScript.refresh)
        let received = await harness.waitForMessages(1, timeout: .milliseconds(500))

        #expect(received == false)
        #expect(try await isRunningFlagSet(harness) == false)
    }

    @Test
    func recoversOnTheNextRunAfterAnException() async throws {
        let harness = try await makeHarness(fetch: FakeFetch.script(throwing: "offline"))
        _ = try await harness.evaluate(ClaudeUsageJavaScript.refresh)
        await sleep(.milliseconds(200))

        _ = try await harness.evaluate(FakeFetch.script())
        _ = try await harness.evaluate(ClaudeUsageJavaScript.refresh)

        #expect(await harness.waitForMessages(1))
        #expect(harness.spy.messages.count == 1)
    }

    // MARK: - Integração com o handler Swift

    @Test
    func successfulMessageIsAcceptedByTheResponseHandler() async throws {
        let harness = try await makeHarness()

        _ = try await harness.evaluate(ClaudeUsageJavaScript.refresh)
        #expect(await harness.waitForMessages(1))
        let body = try #require(harness.spy.bodies.first as? String)

        let snapshot = try ClaudeUsageResponseHandler.process(body)

        #expect(snapshot.sessionPercentage == 46)
        #expect(snapshot.weeklyPercentage == 72)
    }

    @Test
    func failureMessagesAreRejectedByTheResponseHandler() async throws {
        let scripts = [
            FakeFetch.script(organizationsStatus: 403),
            FakeFetch.script(organizationsBody: "[]"),
            FakeFetch.script(usageStatus: 500),
        ]

        for script in scripts {
            let harness = try await makeHarness(fetch: script)
            _ = try await harness.evaluate(ClaudeUsageJavaScript.refresh)
            #expect(await harness.waitForMessages(1))
            let body = try #require(harness.spy.bodies.first as? String)

            #expect(throws: ClaudeUsageResponseHandler.HandlerError.self) {
                try ClaudeUsageResponseHandler.process(body)
            }
        }
    }
}
