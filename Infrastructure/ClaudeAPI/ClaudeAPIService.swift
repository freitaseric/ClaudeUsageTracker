//
//  ClaudeAPIService.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 01/12/26.
//

import Foundation

enum ClaudeAPIError: Error {
    case sessionNotFound
    case invalidURL
    case invalidResponse
    case httpError(Int)
}

final class ClaudeAPIService {
    private let credentialManager = CredentialManager()

    private let baseURL = "https://claude.ai"

    /// Consulta as organizações da conta autenticada
    func fetchOrganizations() async throws -> Data {
        guard let cookieHeader = credentialManager.getCookieHeader() else {
            throw ClaudeAPIError.sessionNotFound
        }

        guard let url = URL(string: "\(baseURL)/api/organizations") else {
            throw ClaudeAPIError.invalidURL
        }

        var request = URLRequest(url: url)

        request.httpMethod = "GET"

        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        request.setValue("https://claude.ai", forHTTPHeaderField: "Origin")
        request.setValue("https://claude.ai", forHTTPHeaderField: "Referer")
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClaudeAPIError.invalidResponse
        }

        print("Status HTTP: \(httpResponse.statusCode)")

        print(
            "Servidor: \(httpResponse.value(forHTTPHeaderField: "Server") ?? "Não informado")"
        )

        print(
            "Cloudflare challenge: \(httpResponse.value(forHTTPHeaderField: "cf-mitigated") ?? "Não informado")"
        )

        print(
            "Content-Type: \(httpResponse.value(forHTTPHeaderField: "Content-Type") ?? "Não informado")"
        )

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            throw ClaudeAPIError.httpError(
                httpResponse.statusCode
            )
        }

        return data
    }
}
