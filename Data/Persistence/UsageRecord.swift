//
//  UsageRecord.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 01/12/26.
//

import Foundation
import SwiftData

@Model
final class UsageRecord {
    var capturedAt: Date

    var sessionPercentage: Int
    var weeklyPercentage: Int

    var sessionResetsAt: Date?
    var weeklyResetsAt: Date?

    init(
        capturedAt: Date = Date(),
        sessionPercentage: Int,
        weeklyPercentage: Int,
        sessionResetsAt: Date?,
        weeklyResetsAt: Date?
    ) {
        self.capturedAt = capturedAt
        self.sessionPercentage = sessionPercentage
        self.weeklyPercentage = weeklyPercentage
        self.sessionResetsAt = sessionResetsAt
        self.weeklyResetsAt = weeklyResetsAt
    }
}
