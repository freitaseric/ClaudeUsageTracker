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

    private var progressColor: Color {
        switch percentage {
        case 0 ..< 70:
            .green
        case 70 ..< 90:
            .orange
        default:
            .red
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Spacer()

                Text("\(percentage)%")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }

            ProgressView(
                value: Double(min(max(percentage, 0), 100)),
                total: 100
            )
            .tint(progressColor)
            .scaleEffect(x: 1, y: 1.3, anchor: .center)

            UsageCountdown(resetsAt: resetsAt)

            if let projection {
                Text(projection)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .animation(.smooth(duration: 0.25), value: percentage)
        .accessibilityElement(children: .combine)
    }
}
