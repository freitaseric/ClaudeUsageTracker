@testable import ClaudeUsageTracker
import Foundation
import Testing

@Suite("CountdownSchedule e rótulo da barra de menus")
struct CountdownScheduleTests {
    init() { UserDefaults.standard.set("pt-BR", forKey: L10n.languageKey) }

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func missingOrExpiredDateHasSingleEntry() {
        #expect(CountdownSchedule.dates(from: now, resetsAt: nil) == [now])
        #expect(CountdownSchedule.dates(from: now, resetsAt: now.addingTimeInterval(-5)) == [now])
    }

    @Test func ticksAlignWithResetAndEndAfterIt() {
        let resets = now.addingTimeInterval(150) // 2min30s
        let dates = CountdownSchedule.dates(from: now, resetsAt: resets)

        // início, resets-120, resets-60, resets (todos com a folga)
        #expect(dates.count == 4)
        #expect(dates.first == now)
        #expect(dates.last! > resets)
        #expect(abs(dates.last!.timeIntervalSince(resets) - CountdownSchedule.slack) < 0.001)
        #expect(dates == dates.sorted())
    }

    @Test func textChangesAtEveryTick() {
        let resets = now.addingTimeInterval(150)
        let texts = CountdownSchedule.dates(from: now, resetsAt: resets)
            .map { UsageCountdown.text(resetsAt: resets, now: $0) }

        #expect(texts == [
            "Reinicia em 2min",
            "Reinicia em 1min",
            "Reinicia em menos de 1min",
            "Aguardando atualização",
        ])
    }

    @Test func menuBarTitle() {
        #expect(MenuBarLabel.title(for: nil) == nil)
        let snapshot = UsageSnapshot(sessionPercentage: 43, weeklyPercentage: 1, sessionResetsAt: nil, weeklyResetsAt: nil)
        #expect(MenuBarLabel.title(for: snapshot) == "43%")
    }
}
