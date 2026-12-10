//
//  UsageRow.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 30/11/26.
//

import SwiftUI

struct UsageRow: View {
    let title: String
    let percentage: Int
    let resetsAt: Date?
    var projection: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(UsageTheme.bodyFont)
                    .fontWeight(.medium)

                Spacer()

                Text("\(percentage)%")
                    .font(UsageTheme.metricFont)
                    .monospacedDigit()
                    .tracking(-0.7)
                    .contentTransition(.numericText())
            }

            UsageProgressBar(percentage: percentage)

            VStack(alignment: .leading, spacing: 2) {
                UsageCountdown(resetsAt: resetsAt)

                if let projection {
                    Text(projection)
                        .font(UsageTheme.smallFont)
                        .foregroundStyle(UsageTheme.inkSubtle)
                        .monospacedDigit()
                }
            }
        }
        .animation(.smooth(duration: 0.25), value: percentage)
        .accessibilityElement(children: .combine)
    }
}

/// Barra de progresso em cápsula (7 pt) com cor por limiar.
struct UsageProgressBar: View {
    let percentage: Int

    private var fraction: Double {
        Double(min(max(percentage, 0), 100)) / 100
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(UsageTheme.track)

                Capsule()
                    .fill(UsageTheme.tier(for: percentage))
                    .frame(width: proxy.size.width * fraction)
            }
        }
        .frame(height: 7)
        .accessibilityElement()
        .accessibilityValue("\(percentage)%")
    }
}
