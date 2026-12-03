import Foundation

enum AppEnvironment {
    /// Ativado pelos testes de UI com `-UITestMode`: sem rede, sem notificações e com dados fixos.
    static let isUITesting = ProcessInfo.processInfo.arguments.contains("-UITestMode")
}
