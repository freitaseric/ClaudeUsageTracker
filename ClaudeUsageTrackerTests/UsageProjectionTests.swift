@testable import ClaudeUsageTracker
import Foundation
import Testing

@Suite("UsageProjection")
struct UsageProjectionTests {
    init() { UserDefaults.standard.set("pt-BR", forKey: L10n.languageKey) }

    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func points(_ values: [Double], every seconds: TimeInterval = 600) -> [(date: Date, value: Double)] {
        values.enumerated().map { (t0.addingTimeInterval(Double($0.offset) * seconds), $0.element) }
    }

    @Test func linearGrowthProjectsTimeToLimit() throws {
        // 10 pontos percentuais a cada 10 min => 1 pp/min; faltam 70 pp após 30%.
        let pts = points([10, 20, 30])
        let now = pts.last!.date
        let eta = try #require(UsageProjection.timeToLimit(points: pts, now: now, resetsAt: nil))
        #expect(abs(eta - 70 * 60) < 1)
    }

    @Test func nilWithoutEnoughData() {
        #expect(UsageProjection.timeToLimit(points: points([10]), now: t0, resetsAt: nil) == nil)
        #expect(UsageProjection.timeToLimit(points: points([10, 20], every: 60), now: t0, resetsAt: nil) == nil)
    }

    @Test func nilWhenFlatOrDecreasing() {
        #expect(UsageProjection.timeToLimit(points: points([30, 30, 30]), now: t0, resetsAt: nil) == nil)
        #expect(UsageProjection.timeToLimit(points: points([30, 20, 10]), now: t0, resetsAt: nil) == nil)
    }

    @Test func nilWhenResetComesFirst() {
        let pts = points([10, 20, 30])
        let now = pts.last!.date
        let resets = now.addingTimeInterval(3_600)
        #expect(UsageProjection.timeToLimit(points: pts, now: now, resetsAt: resets) == nil)
    }

    @Test func sessionETAIgnoresSamplesBeforeCurrentWindow() throws {
        let resets = t0.addingTimeInterval(5 * 3_600)
        let old = UsageSample(date: t0.addingTimeInterval(-3_600), session: 95, weekly: 0)
        let a = UsageSample(date: t0, session: 10, weekly: 0)
        let b = UsageSample(date: t0.addingTimeInterval(600), session: 20, weekly: 0)
        let c = UsageSample(date: t0.addingTimeInterval(1_200), session: 30, weekly: 0)
        let eta = try #require(UsageProjection.sessionETA(
            samples: [old, a, b, c],
            now: c.date,
            resetsAt: resets
        ))
        #expect(abs(eta - 70 * 60) < 1)
    }

    @Test func textFormatting() {
        #expect(UsageProjection.text(eta: 2 * 3_600 + 10 * 60) == "No ritmo atual, atinge o limite em ~2h 10min")
    }
}
