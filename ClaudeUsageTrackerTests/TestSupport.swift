@testable import ClaudeUsageTracker
import Foundation
import SwiftData
import WebKit

// MARK: - Payloads

enum Fixtures {
    static let validUsageJSON = """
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

    static let sessionResetDate = ISO8601DateFormatter().date(from: "2026-12-02T20:00:00Z")!
    static let weeklyResetDate = ISO8601DateFormatter().date(from: "2026-12-08T00:00:00Z")!

    static func usageJSON(
        session: Double?,
        weekly: Double?,
        sessionResetsAt: String? = "2026-12-02T20:00:00Z",
        weeklyResetsAt: String? = "2026-12-08T00:00:00Z"
    ) -> String {
        func limit(_ utilization: Double?, _ resetsAt: String?) -> [String: Any] {
            [
                "utilization": utilization.map { $0 as Any } ?? NSNull(),
                "resets_at": resetsAt.map { $0 as Any } ?? NSNull(),
            ]
        }

        let object: [String: Any] = [
            "five_hour": limit(session, sessionResetsAt),
            "seven_day": limit(weekly, weeklyResetsAt),
        ]

        return jsonString(object)
    }

    /// Monta a mensagem que o JavaScript envia para o app.
    static func handlerMessage(
        stage: String? = "usage",
        status: Any? = 200,
        data: Any? = nil,
        error: Any? = nil
    ) -> String {
        var response: [String: Any] = [:]
        if let stage {
            response["etapa"] = stage
        }
        if let status {
            response["status"] = status
        }
        if let data {
            response["data"] = data
        }
        if let error {
            response["erro"] = error
        }
        return jsonString(response)
    }

    static func jsonString(_ object: Any) -> String {
        let data = try! JSONSerialization.data(
            withJSONObject: object,
            options: [.fragmentsAllowed, .sortedKeys]
        )
        return String(decoding: data, as: UTF8.self)
    }

    /// Codifica uma string Swift como literal de string JavaScript.
    static func jsLiteral(_ string: String) -> String {
        jsonString(string)
    }
}

// MARK: - SwiftData

@MainActor
func makeInMemoryContainer() throws -> ModelContainer {
    let schema = Schema([UsageRecord.self])
    let configuration = ModelConfiguration(
        schema: schema,
        isStoredInMemoryOnly: true
    )
    return try ModelContainer(for: schema, configurations: [configuration])
}

// MARK: - Async helpers

/// Aguarda até a condição ser verdadeira ou o tempo acabar, mantendo o run loop principal livre.
@MainActor
@discardableResult
func waitUntil(
    timeout: Duration = .seconds(5),
    _ condition: @MainActor () -> Bool
) async -> Bool {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout

    while !condition() {
        if clock.now >= deadline {
            return false
        }
        try? await Task.sleep(for: .milliseconds(10))
    }

    return true
}

@MainActor
func sleep(_ duration: Duration) async {
    try? await Task.sleep(for: duration)
}

// MARK: - WebKit helpers

/// Coleta todas as mensagens recebidas de um `WKUserContentController`.
final class ScriptMessageSpy: NSObject, WKScriptMessageHandler {
    private(set) var messages: [WKScriptMessage] = []

    var bodies: [Any] {
        messages.map(\.body)
    }

    func userContentController(
        _: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        messages.append(message)
    }
}

/// Aguarda o fim de uma navegação.
final class NavigationWaiter: NSObject, WKNavigationDelegate {
    private(set) var finished = false
    private(set) var failure: Error?

    func webView(_: WKWebView, didFinish _: WKNavigation!) {
        finished = true
    }

    func webView(_: WKWebView, didFail _: WKNavigation!, withError error: Error) {
        failure = error
    }

    func webView(_: WKWebView, didFailProvisionalNavigation _: WKNavigation!, withError error: Error) {
        failure = error
    }
}

@MainActor
@discardableResult
func evaluateJavaScript(_ script: String, in webView: WKWebView) async throws -> Any? {
    try await withCheckedThrowingContinuation { continuation in
        webView.evaluateJavaScript(script) { result, error in
            if let error {
                continuation.resume(throwing: error)
            } else {
                continuation.resume(returning: result)
            }
        }
    }
}

/// WebView local (sem rede) com um espião registrado sob o nome usado pelo app.
@MainActor
final class JavaScriptHarness {
    let webView: WKWebView
    let spy = ScriptMessageSpy()
    private let navigationWaiter = NavigationWaiter()

    init(handlerName: String = "organizations") {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(spy, name: handlerName)
        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = navigationWaiter
    }

    func loadBlankPage() async throws {
        webView.loadHTMLString(
            "<html><body></body></html>",
            baseURL: URL(string: "https://claude.ai/")
        )

        let loaded = await waitUntil { self.navigationWaiter.finished || self.navigationWaiter.failure != nil }
        if let failure = navigationWaiter.failure {
            throw failure
        }
        guard loaded else {
            throw HarnessError.timeout
        }
    }

    func evaluate(_ script: String) async throws -> Any? {
        try await evaluateJavaScript(script, in: webView)
    }

    func waitForMessages(_ count: Int, timeout: Duration = .seconds(5)) async -> Bool {
        await waitUntil(timeout: timeout) { self.spy.messages.count >= count }
    }

    enum HarnessError: Error {
        case timeout
    }
}

/// Script que substitui `window.fetch` por um falso, sem acesso à rede.
enum FakeFetch {
    static func script(
        organizationsStatus: Int = 200,
        organizationsBody: String = #"[{"uuid":"org-123","capabilities":["chat"]}]"#,
        usageStatus: Int = 200,
        usageBody: String = Fixtures.validUsageJSON,
        throwing errorMessage: String? = nil
    ) -> String {
        let throwLine = errorMessage.map { "throw new Error(\(Fixtures.jsLiteral($0)));" } ?? ""

        return """
        window.__fetchCalls = [];
        window.fetch = async (url, options) => {
            window.__fetchCalls.push({ url: String(url), options: options });
            \(throwLine)
            const isUsage = String(url).endsWith('/usage');
            const status = isUsage ? \(usageStatus) : \(organizationsStatus);
            const body = isUsage ? \(Fixtures.jsLiteral(usageBody)) : \(Fixtures.jsLiteral(organizationsBody));
            return {
                ok: status >= 200 && status < 300,
                status: status,
                json: async () => JSON.parse(body),
                text: async () => body
            };
        };
        true;
        """
    }

    static func htmlPage(
        organizationsStatus: Int = 200,
        organizationsBody: String = #"[{"uuid":"org-123","capabilities":["chat"]}]"#,
        usageStatus: Int = 200,
        usageBody: String = Fixtures.validUsageJSON
    ) -> String {
        """
        <html><head><script>
        \(script(
            organizationsStatus: organizationsStatus,
            organizationsBody: organizationsBody,
            usageStatus: usageStatus,
            usageBody: usageBody
        ))
        </script></head><body></body></html>
        """
    }
}
