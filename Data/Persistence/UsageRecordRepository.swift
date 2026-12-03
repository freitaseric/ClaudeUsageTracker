//
//  UsageRecordRepository.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 02/12/26.
//

import Foundation
import SwiftData

@MainActor
final class UsageRecordRepository {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func save(_ snapshot: UsageSnapshot) throws {
        let record = UsageRecord(
            capturedAt: snapshot.capturedAt,
            sessionPercentage: snapshot.sessionPercentage,
            weeklyPercentage: snapshot.weeklyPercentage,
            sessionResetsAt: snapshot.sessionResetsAt,
            weeklyResetsAt: snapshot.weeklyResetsAt
        )

        modelContext.insert(record)
        try modelContext.save()
    }

    func samples(since date: Date) throws -> [UsageSample] {
        let descriptor = FetchDescriptor<UsageRecord>(
            predicate: #Predicate { $0.capturedAt >= date },
            sortBy: [SortDescriptor(\.capturedAt)]
        )

        return try modelContext.fetch(descriptor).map {
            UsageSample(
                date: $0.capturedAt,
                session: $0.sessionPercentage,
                weekly: $0.weeklyPercentage
            )
        }
    }
}
