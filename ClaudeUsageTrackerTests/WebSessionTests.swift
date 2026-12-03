import AppKit
@testable import ClaudeUsageTracker
import Foundation
import SwiftUI
import Testing
import WebKit

@MainActor
@Suite("WeakScriptMessageHandler", .serialized)
struct WeakScriptMessageHandlerTests {
    @Test
    func forwardsMessagesToTheDelegate() async throws {
        let spy = ScriptMessageSpy()
        let handler = WeakScriptMessageHandler(delegate: spy)
        let harness = JavaScriptHarness(handlerName: "spy-only")
        harness.webView.configuration.userContentController.add(handler, name: "forwarded")
        try await harness.loadBlankPage()

        _ = try await harness.evaluate(#"window.webkit.messageHandlers.forwarded.postMessage("olá"); true;"#)

        #expect(await waitUntil { spy.messages.count == 1 })
        #expect(spy.messages.first?.name == "forwarded")
        #expect(spy.messages.first?.body as? String == "olá")
    }

    @Test
    func doesNotRetainTheDelegate() throws {
        var spy: ScriptMessageSpy? = ScriptMessageSpy()
        weak var weakSpy = spy
        let handler = try WeakScriptMessageHandler(delegate: #require(spy))

        spy = nil

        #expect(weakSpy == nil)
        #expect(handler.delegate == nil)
    }

    @Test
    func dropsMessagesAfterTheDelegateIsReleased() async throws {
        var spy: ScriptMessageSpy? = ScriptMessageSpy()
        let handler = try WeakScriptMessageHandler(delegate: #require(spy))
        let harness = JavaScriptHarness(handlerName: "spy-only")
        harness.webView.configuration.userContentController.add(handler, name: "forwarded")
        try await harness.loadBlankPage()
        spy = nil

        // Não deve travar nem lançar.
        _ = try await harness.evaluate(#"window.webkit.messageHandlers.forwarded.postMessage("x"); true;"#)
        await sleep(.milliseconds(100))

        #expect(handler.delegate == nil)
    }
}

@MainActor
@Suite("ClaudeWebSession", .serialized)
struct ClaudeWebSessionTests {
    /// Cria a sessão e cancela imediatamente o carregamento real de claude.ai.
    private func makeSession() -> (ClaudeWebSession, UsageMonitor) {
        let monitor = UsageMonitor()
        let session = ClaudeWebSession(monitor: monitor)
        session.webView.stopLoading()
        return (session, monitor)
    }

    /// Captura uma `WKScriptMessage` real enviada por uma página local.
    private func captureMessage(name: String, bodyJS: String) async throws -> WKScriptMessage {
        let harness = JavaScriptHarness(handlerName: name)
        try await harness.loadBlankPage()
        _ = try await harness.evaluate("window.webkit.messageHandlers[\(Fixtures.jsLiteral(name))].postMessage(\(bodyJS)); true;")
        try #require(await harness.waitForMessages(1))
        return harness.spy.messages[0]
    }

    private func deliver(_ message: WKScriptMessage, to session: ClaudeWebSession) {
        session.userContentController(
            session.webView.configuration.userContentController,
            didReceive: message
        )
    }

    // MARK: - Configuração

    @Test
    func configuresTheWebViewOnInit() {
        let (session, _) = makeSession()

        #expect(session.webView.navigationDelegate === session)
    }

    @Test
    func startsLoadingTheClaudeUsagePage() {
        let monitor = UsageMonitor()
        let session = ClaudeWebSession(monitor: monitor)
        defer { session.webView.stopLoading() }

        #expect(session.webView.url?.absoluteString == "https://claude.ai/settings/usage")
    }

    @Test
    func doesNotTouchTheMonitorOnInit() {
        let (_, monitor) = makeSession()

        #expect(monitor.connectionStatus == .waiting)
        #expect(monitor.snapshot == nil)
    }

    @Test
    func isReleasedWhenNoLongerReferenced() async {
        weak var weakSession: ClaudeWebSession?

        do {
            let (session, _) = makeSession()
            weakSession = session
        }

        #expect(await waitUntil(timeout: .seconds(2)) { weakSession == nil })
    }

    // MARK: - Fluxo completo com página local

    @Test
    func pageLoadTriggersRefreshAndUpdatesTheMonitor() async {
        let (session, monitor) = makeSession()

        session.webView.loadHTMLString(FakeFetch.htmlPage(), baseURL: URL(string: "https://claude.ai/"))

        #expect(await waitUntil { monitor.connectionStatus == .connected })
        #expect(monitor.snapshot?.sessionPercentage == 46)
        #expect(monitor.snapshot?.weeklyPercentage == 72)
        #expect(monitor.lastUpdatedAt != nil)
    }

    @Test
    func pageLoadWithHttpFailureReportsError() async {
        let (session, monitor) = makeSession()

        session.webView.loadHTMLString(
            FakeFetch.htmlPage(organizationsStatus: 403),
            baseURL: URL(string: "https://claude.ai/")
        )

        #expect(await waitUntil { monitor.connectionStatus == .error })
        #expect(monitor.snapshot == nil)
    }

    @Test
    func monitorRefreshRequestRunsTheScriptAgain() async throws {
        let (session, monitor) = makeSession()
        session.webView.loadHTMLString(FakeFetch.htmlPage(), baseURL: URL(string: "https://claude.ai/"))
        try #require(await waitUntil { monitor.connectionStatus == .connected })
        await sleep(.milliseconds(50))

        let newUsage = Fixtures.usageJSON(session: 5, weekly: 95)
        _ = try await evaluateJavaScript(FakeFetch.script(usageBody: newUsage), in: session.webView)
        monitor.requestRefresh()
        #expect(monitor.connectionStatus == .updating)

        #expect(await waitUntil { monitor.snapshot?.sessionPercentage == 5 })
        #expect(monitor.snapshot?.weeklyPercentage == 95)
        #expect(monitor.connectionStatus == .connected)
    }

    /// Bug: uma exceção no JS (ex.: rede offline) não gera mensagem nenhuma,
    /// então o monitor fica preso em `.updating` indefinidamente.
    @Test
    func networkFailureDuringRefreshLeavesMonitorStuckUpdating() async throws {
        let (session, monitor) = makeSession()
        session.webView.loadHTMLString(FakeFetch.htmlPage(), baseURL: URL(string: "https://claude.ai/"))
        try #require(await waitUntil { monitor.connectionStatus == .connected })
        await sleep(.milliseconds(50))
        let snapshotID = monitor.snapshot?.id

        _ = try await evaluateJavaScript(FakeFetch.script(throwing: "offline"), in: session.webView)
        monitor.requestRefresh()
        await sleep(.milliseconds(500))

        #expect(monitor.connectionStatus == .updating)
        #expect(monitor.snapshot?.id == snapshotID)
    }

    /// Sem página carregada, o `fetch` relativo lança exceção e cai no mesmo bug:
    /// nenhuma mensagem chega e o status fica em `.updating`.
    @Test
    func refreshWithoutAnyPageLeavesMonitorStuckUpdating() async {
        let (_, monitor) = makeSession()

        monitor.requestRefresh()
        await sleep(.milliseconds(500))

        #expect(monitor.connectionStatus == .updating)
    }

    @Test
    func refreshIsNotTriggeredByTheInitialRequestID() async {
        let (_, monitor) = makeSession()

        await sleep(.milliseconds(200))

        #expect(monitor.connectionStatus == .waiting)
    }

    // MARK: - Mensagens do JavaScript

    @Test
    func validMessageUpdatesTheMonitor() async throws {
        let (session, monitor) = makeSession()
        let body = Fixtures.handlerMessage(data: Fixtures.validUsageJSON)
        let message = try await captureMessage(name: "organizations", bodyJS: Fixtures.jsLiteral(body))

        deliver(message, to: session)

        #expect(await waitUntil { monitor.connectionStatus == .connected })
        #expect(monitor.snapshot?.sessionPercentage == 46)
    }

    @Test
    func messageFromAnotherHandlerIsRejected() async throws {
        let (session, monitor) = makeSession()
        let body = Fixtures.handlerMessage(data: Fixtures.validUsageJSON)
        let message = try await captureMessage(name: "outro", bodyJS: Fixtures.jsLiteral(body))

        deliver(message, to: session)

        #expect(await waitUntil { monitor.connectionStatus == .error })
        #expect(monitor.snapshot == nil)
    }

    @Test(arguments: [
        #"{"etapa": "usage", "status": 200}"#,
        "42",
        "true",
        #"["a"]"#,
        "null",
    ])
    func nonStringBodyIsRejected(bodyJS: String) async throws {
        let (session, monitor) = makeSession()
        let message = try await captureMessage(name: "organizations", bodyJS: bodyJS)

        deliver(message, to: session)

        #expect(await waitUntil { monitor.connectionStatus == .error })
    }

    @Test(arguments: [
        Fixtures.handlerMessage(stage: "organizations", status: 401),
        Fixtures.handlerMessage(error: "falhou"),
        Fixtures.handlerMessage(data: "{}"),
        Fixtures.handlerMessage(data: "inválido"),
        "não é json",
    ])
    func unprocessableMessageReportsError(body: String) async throws {
        let (session, monitor) = makeSession()
        let message = try await captureMessage(name: "organizations", bodyJS: Fixtures.jsLiteral(body))

        deliver(message, to: session)

        #expect(await waitUntil { monitor.connectionStatus == .error })
        #expect(monitor.snapshot == nil)
    }

    @Test
    func errorMessageKeepsThePreviousSnapshot() async throws {
        let (session, monitor) = makeSession()
        let good = try await captureMessage(
            name: "organizations",
            bodyJS: Fixtures.jsLiteral(Fixtures.handlerMessage(data: Fixtures.validUsageJSON))
        )
        let bad = try await captureMessage(
            name: "organizations",
            bodyJS: Fixtures.jsLiteral(Fixtures.handlerMessage(stage: "usage", status: 500))
        )

        deliver(good, to: session)
        try #require(await waitUntil { monitor.connectionStatus == .connected })
        let snapshotID = monitor.snapshot?.id

        deliver(bad, to: session)

        #expect(await waitUntil { monitor.connectionStatus == .error })
        #expect(monitor.snapshot?.id == snapshotID)
    }

    // MARK: - Erros de navegação

    @Test(arguments: [
        NSURLErrorTimedOut,
        NSURLErrorNotConnectedToInternet,
        NSURLErrorCannotFindHost,
        NSURLErrorSecureConnectionFailed,
    ])
    func navigationFailureReportsError(code: Int) {
        let (session, monitor) = makeSession()
        let error = NSError(domain: NSURLErrorDomain, code: code)

        session.webView(session.webView, didFail: nil, withError: error)

        #expect(monitor.connectionStatus == .error)
    }

    @Test(arguments: [
        NSURLErrorTimedOut,
        NSURLErrorNotConnectedToInternet,
    ])
    func provisionalNavigationFailureReportsError(code: Int) {
        let (session, monitor) = makeSession()
        let error = NSError(domain: NSURLErrorDomain, code: code)

        session.webView(session.webView, didFailProvisionalNavigation: nil, withError: error)

        #expect(monitor.connectionStatus == .error)
    }

    @Test
    func cancelledNavigationIsIgnored() {
        let (session, monitor) = makeSession()
        let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled)

        session.webView(session.webView, didFail: nil, withError: error)
        session.webView(session.webView, didFailProvisionalNavigation: nil, withError: error)

        #expect(monitor.connectionStatus == .waiting)
    }

    @Test
    func cancelledNavigationDoesNotOverrideConnectedStatus() {
        let (session, monitor) = makeSession()
        monitor.updateUsage(with: UsageSnapshot(
            sessionPercentage: 1,
            weeklyPercentage: 2,
            sessionResetsAt: nil,
            weeklyResetsAt: nil
        ))

        session.webView(
            session.webView,
            didFailProvisionalNavigation: nil,
            withError: NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled)
        )

        #expect(monitor.connectionStatus == .connected)
    }

    /// Caracterização: o filtro compara só o código, não o domínio.
    @Test
    func cancelCodeFromAnyDomainIsIgnored() {
        let (session, monitor) = makeSession()
        let error = NSError(domain: "OutroDominio", code: NSURLErrorCancelled)

        session.webView(session.webView, didFail: nil, withError: error)

        #expect(monitor.connectionStatus == .waiting)
    }

    @Test
    func webKitErrorsReportError() {
        let (session, monitor) = makeSession()
        let error = NSError(domain: WKError.errorDomain, code: WKError.Code.webContentProcessTerminated.rawValue)

        session.webView(session.webView, didFail: nil, withError: error)

        #expect(monitor.connectionStatus == .error)
    }
}

@MainActor
@Suite("ClaudeWebView", .serialized)
struct ClaudeWebViewTests {
    @Test
    func hostsTheSessionWebView() async {
        let session = ClaudeWebSession(monitor: UsageMonitor())
        session.webView.stopLoading()

        let hosting = NSHostingView(rootView: ClaudeWebView(session: session))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 650),
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()

        #expect(await waitUntil { session.webView.window === window })
        #expect(session.webView.isDescendant(of: hosting))

        window.contentView = nil
    }
}
