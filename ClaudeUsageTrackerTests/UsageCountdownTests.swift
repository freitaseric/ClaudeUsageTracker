@testable import ClaudeUsageTracker
import Foundation
import Testing

@Suite("UsageCountdown")
struct UsageCountdownTests {
    init() { UserDefaults.standard.set("pt-BR", forKey: L10n.languageKey) }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func text(after seconds: TimeInterval) -> String {
        UsageCountdown.text(resetsAt: now.addingTimeInterval(seconds), now: now)
    }

    @Test func distantDateShowsDaysAndHours() {
        #expect(text(after: 5 * 86_400 + 12 * 3_600 + 30) == "Reinicia em 5d 12h")
    }

    @Test func withinOneDayShowsHoursAndMinutes() {
        #expect(text(after: 4 * 3_600 + 32 * 60 + 10) == "Reinicia em 4h 32min")
    }

    @Test func exactlyOneDayShowsDays() {
        #expect(text(after: 86_400) == "Reinicia em 1d 0h")
    }

    @Test func underOneHourShowsMinutes() {
        #expect(text(after: 42 * 60 + 5) == "Reinicia em 42min")
    }

    @Test func underOneMinute() {
        #expect(text(after: 30) == "Reinicia em menos de 1min")
    }

    @Test func expiredDate() {
        #expect(text(after: -60) == "Aguardando atualização")
        #expect(text(after: 0) == "Aguardando atualização")
    }

    @Test func missingDate() {
        #expect(UsageCountdown.text(resetsAt: nil, now: now) == "Reinicialização indisponível")
    }
}
