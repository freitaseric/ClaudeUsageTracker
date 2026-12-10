//
//  UsageMonitor.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 30/11/26.
//

import Combine
import Foundation
import SwiftData

enum ConnectionStatus {
    case waiting
    case updating
    case connected
    case error
}

@MainActor
final class UsageMonitor: ObservableObject {
    @Published var snapshot: UsageSnapshot?
    @Published var refreshRequestID = UUID()

    @Published var lastUpdatedAt: Date?
    @Published var connectionStatus: ConnectionStatus = .waiting
    @Published var needsLogin = false
    @Published private(set) var history: [UsageSample] = []

    /// Notificações de limite (opcional; desativado em testes).
    var notifier: UsageNotifying?

    /// Quando definido, `requestRefresh` devolve esta leitura sem acessar a rede (testes de UI).
    private var stubbedSnapshot: UsageSnapshot?

    static let historyRetention: TimeInterval = 7 * 86_400

    private var refreshScheduler = UsageRefreshScheduler()
    private var isAutoRefreshing = false
    private var repository: UsageRecordRepository?

    func configurePersistence(context: ModelContext) {
        guard repository == nil else {
            return
        }

        repository = UsageRecordRepository(modelContext: context)

        let since = Date().addingTimeInterval(-Self.historyRetention)
        if let stored = try? repository?.samples(since: since) {
            history = stored + history
        }
    }

    func useStubbedSnapshot(_ snapshot: UsageSnapshot) {
        stubbedSnapshot = snapshot
        updateUsage(with: snapshot)
    }

    func updateUsage(with snapshot: UsageSnapshot) {
        let previous = self.snapshot
        self.snapshot = snapshot
        lastUpdatedAt = Date()
        connectionStatus = .connected
        needsLogin = false

        appendToHistory(snapshot)

        if AppSettings.shared.notificationsEnabled {
            for alert in UsageAlertPolicy.alerts(previous: previous, current: snapshot) {
                notifier?.deliver(alert)
            }
        }

        guard let repository else {
            print("Banco de dados ainda não configurado.")
            return
        }

        do {
            try repository.save(snapshot)
            print("Registro de utilização salvo com sucesso.")
        } catch {
            print("Erro ao salvar histórico: \(error.localizedDescription)")
        }
    }

    private func appendToHistory(_ snapshot: UsageSnapshot) {
        history.append(
            UsageSample(
                date: snapshot.capturedAt,
                session: snapshot.sessionPercentage,
                weekly: snapshot.weeklyPercentage
            )
        )

        let cutoff = snapshot.capturedAt.addingTimeInterval(-Self.historyRetention)
        history.removeAll { $0.date < cutoff }
    }

    func requestRefresh() {
        if let stubbedSnapshot {
            updateUsage(with: stubbedSnapshot)
            return
        }

        connectionStatus = .updating
        refreshRequestID = UUID()
    }

    func reportError() {
        guard stubbedSnapshot == nil else {
            return
        }
        connectionStatus = .error
    }

    /// A sessão do claude.ai expirou (HTTP 401/403): o usuário precisa entrar novamente.
    func reportAuthExpired() {
        guard stubbedSnapshot == nil else {
            return
        }
        connectionStatus = .error
        needsLogin = true
    }

    /// Altera o intervalo de atualização automática (reinicia o agendador se já estiver ativo).
    func setRefreshInterval(_ interval: TimeInterval) {
        refreshScheduler.stop()
        refreshScheduler = UsageRefreshScheduler(interval: interval)
        if isAutoRefreshing {
            startAutomaticRefresh()
        }
    }

    func startAutomaticRefresh() {
        isAutoRefreshing = true
        refreshScheduler.start { [weak self] in
            self?.requestRefresh()
        }
    }

    func stopAutomaticRefresh() {
        isAutoRefreshing = false
        refreshScheduler.stop()
    }
}
