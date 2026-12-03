//
//  ClaudeUsageResponseHandler.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 02/12/26.
//

import Foundation

enum ClaudeUsageResponseHandler {
    enum HandlerError: Error {
        case invalidResponse
        case apiError(String)
        case httpError(stage: String, status: Int)
        case missingUsageData
        case incompleteUsageData
    }

    static func process(_ jsonString: String) throws -> UsageSnapshot {
        guard let data = jsonString.data(using: .utf8) else {
            throw HandlerError.invalidResponse
        }

        let response: [String: Any]

        do {
            guard let json = try JSONSerialization.jsonObject(
                with: data
            ) as? [String: Any] else {
                throw HandlerError.invalidResponse
            }

            response = json
        } catch let error as HandlerError {
            throw error
        } catch {
            throw HandlerError.invalidResponse
        }

        if let error = response["erro"] as? String {
            throw HandlerError.apiError(error)
        }

        let stage = response["etapa"] as? String ?? "desconhecida"
        let status = response["status"] as? Int ?? 0

        guard status == 200 else {
            throw HandlerError.httpError(stage: stage, status: status)
        }

        guard
            stage == "usage",
            let content = response["data"] as? String,
            let contentData = content.data(using: .utf8)
        else {
            throw HandlerError.missingUsageData
        }

        let usage = try ClaudeUsageResponse.decode(from: contentData)

        guard
            let session = usage.fiveHour,
            let weekly = usage.sevenDay,
            let sessionUtilization = session.utilization,
            let weeklyUtilization = weekly.utilization
        else {
            throw HandlerError.incompleteUsageData
        }

        return UsageSnapshot(
            sessionPercentage: Int(sessionUtilization.rounded()),
            weeklyPercentage: Int(weeklyUtilization.rounded()),
            sessionResetsAt: session.resetsAt,
            weeklyResetsAt: weekly.resetsAt
        )
    }
}
