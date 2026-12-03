//
//  UsageSnapshot.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 30/11/26.
//

import Foundation

struct UsageSnapshot: Identifiable {
    let id: UUID
    let capturedAt: Date

    let sessionPercentage: Int
    let weeklyPercentage: Int

    let sessionResetsAt: Date?
    let weeklyResetsAt: Date?

    init(
        sessionPercentage: Int,
        weeklyPercentage: Int,
        sessionResetsAt: Date?,
        weeklyResetsAt: Date?
    ) {
        id = UUID()
        capturedAt = Date()

        self.sessionPercentage = sessionPercentage
        self.weeklyPercentage = weeklyPercentage

        self.sessionResetsAt = sessionResetsAt
        self.weeklyResetsAt = weeklyResetsAt
    }
}
