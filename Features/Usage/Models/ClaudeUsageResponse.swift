//
//  ClaudeUsageResponse.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 01/12/26.
//

import Foundation

struct ClaudeUsageResponse: Decodable {
    let fiveHour: UsageLimit?
    let sevenDay: UsageLimit?

    enum CodingKeys: String, CodingKey {
        case fiveHour = "five_hour"
        case sevenDay = "seven_day"
    }
}

struct UsageLimit: Decodable {
    let utilization: Double?
    let resetsAt: Date?
    let usedDollars: Double?
    let limitDollars: Double?
    let remainingDollars: Double?
    let lockedReason: String?

    enum CodingKeys: String, CodingKey {
        case utilization
        case resetsAt = "resets_at"
        case usedDollars = "used_dollars"
        case limitDollars = "limit_dollars"
        case remainingDollars = "remaining_dollars"
        case lockedReason = "locked_reason"
    }
}

extension ClaudeUsageResponse {
    static func decode(from data: Data) throws -> ClaudeUsageResponse {
        let decoder = JSONDecoder()

        decoder.dateDecodingStrategy = .iso8601

        return try decoder.decode(ClaudeUsageResponse.self, from: data)
    }
}
