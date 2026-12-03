import Foundation
import Security
import WebKit

final class CredentialManager {
    private let service = "ClaudeUsageTracker"
    private let account = "claude-cookie-header"

    private let requiredCookies: Set<String> = [
        "sessionKey",
        "__cf_bm",
        "cf_clearance",
        "_cfuvid",
        "anthropic-device-id",
    ]

    /// Salva os cookies de autenticação no Keychain
    func saveCookies(_ cookies: [HTTPCookie]) -> Bool {
        let selectedCookies = cookies.filter {
            requiredCookies.contains($0.name)
                && ($0.domain == "claude.ai" || $0.domain == ".claude.ai")
        }

        guard
            selectedCookies.contains(
                where: { $0.name == "sessionKey" }
            )
        else {
            return false
        }

        let headers = HTTPCookie.requestHeaderFields(
            with: selectedCookies
        )

        guard
            let cookieHeader = headers["Cookie"],
            let data = cookieHeader.data(using: .utf8)
        else {
            return false
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
        ]

        SecItemDelete(query as CFDictionary)

        let status = SecItemAdd(
            query as CFDictionary,
            nil
        )

        return status == errSecSuccess
    }

    /// Recupera o cabeçalho de cookies
    func getCookieHeader() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var result: CFTypeRef?

        let status = SecItemCopyMatching(
            query as CFDictionary,
            &result
        )

        guard
            status == errSecSuccess,
            let data = result as? Data
        else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    /// Remove os cookies armazenados
    func deleteCookies() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]

        let status = SecItemDelete(query as CFDictionary)

        return status == errSecSuccess || status == errSecItemNotFound
    }
}
