import Combine
import SwiftUI
import WebKit

@MainActor
final class ClaudeWebSession: NSObject, ObservableObject {
    let webView: WKWebView

    private let monitor: UsageMonitor

    private var refreshCancellable: AnyCancellable?
    private var scriptMessageHandler: WeakScriptMessageHandler?

    init(monitor: UsageMonitor) {
        self.monitor = monitor

        let configuration = WKWebViewConfiguration()
        let contentController = configuration.userContentController

        webView = WKWebView(
            frame: .zero,
            configuration: configuration
        )

        super.init()
        refreshCancellable = monitor.$refreshRequestID
            .dropFirst()
            .sink { [weak self] _ in
                self?.refresh()
            }

        let handler = WeakScriptMessageHandler(delegate: self)
        scriptMessageHandler = handler

        contentController.add(
            handler,
            name: "organizations"
        )

        webView.navigationDelegate = self

        let url = URL(
            string: "https://claude.ai/settings/usage"
        )!

        webView.load(URLRequest(url: url))
    }

    private func refresh() {
        webView.evaluateJavaScript(ClaudeUsageJavaScript.refresh) { _, error in
            if let error = error {
                print("Erro ao executar JavaScript:")
                print(error.localizedDescription)

                Task { @MainActor in
                    self.monitor.reportError()
                }
            } else {
              print("JavaScript de atualização executado.")
            }
        }
    }
}

extension ClaudeWebSession: WKNavigationDelegate {
    func webView(
        _: WKWebView,
        didFinish _: WKNavigation!
    ) {
        print("Página do Claude.ai carregada.")
        refresh()
    }

    func webView(
        _: WKWebView,
        didFail _: WKNavigation!,
        withError error: Error
    ) {
        handleNavigationError(error)
    }

    func webView(
        _: WKWebView,
        didFailProvisionalNavigation _: WKNavigation!,
        withError error: Error
    ) {
        handleNavigationError(error)
    }

    private func handleNavigationError(_ error: Error) {
        let nsError = error as NSError

        // Cancelamentos de navegação são esperados em alguns fluxos do WebKit.
        guard nsError.code != NSURLErrorCancelled else {
            return
        }

        print("Erro ao carregar Claude.ai:")
        print(error.localizedDescription)

        monitor.reportError()
    }
}

extension ClaudeWebSession: WKScriptMessageHandler {
    nonisolated func userContentController(
        _: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        Task { @MainActor [weak self] in
            self?.processMessage(message)
        }
    }

    private func processMessage(_ message: WKScriptMessage) {
        guard
            message.name == "organizations",
            let jsonString = message.body as? String
        else {
            print("Resposta inválida.")
            monitor.reportError()
            return
        }

        do {
            let snapshot = try ClaudeUsageResponseHandler.process(jsonString)
            monitor.updateUsage(with: snapshot)
            print("Dados de utilização atualizados com sucesso.")
        } catch {
            print("Erro ao processar resposta do Claude.")
            print(error.localizedDescription)

            if case let ClaudeUsageResponseHandler.HandlerError.httpError(_, status) = error,
               status == 401 || status == 403
            {
                monitor.reportAuthExpired()
            } else {
                monitor.reportError()
            }
        }
    }
}
