@testable import ClaudeUsageTracker
import Foundation
import Testing

/// Testes que usam o Keychain real (serviço "ClaudeUsageTracker").
/// Rodam em série e só gravam quando não há credencial salva, para não apagar a do usuário.
@MainActor
@Suite("Keychain", .serialized)
struct KeychainBackedTests {
    @Sendable
    nonisolated static func keychainIsEmpty() async -> Bool {
        await MainActor.run {
            CredentialManager().getCookieHeader() == nil
        }
    }

    static func cookie(
        _ name: String,
        _ value: String,
        domain: String = "claude.ai"
    ) -> HTTPCookie {
        HTTPCookie(properties: [
            .name: name,
            .value: value,
            .domain: domain,
            .path: "/",
        ])!
    }

    // MARK: - CredentialManager (sem gravar)

    @MainActor
    @Suite("CredentialManager rejections")
    struct CredentialManagerRejectionTests {
        @Test
        func rejectsAnEmptyCookieList() {
            #expect(CredentialManager().saveCookies([]) == false)
        }

        @Test
        func rejectsCookiesWithoutSessionKey() {
            let cookies = [
                KeychainBackedTests.cookie("__cf_bm", "a"),
                KeychainBackedTests.cookie("cf_clearance", "b"),
                KeychainBackedTests.cookie("_cfuvid", "c"),
                KeychainBackedTests.cookie("anthropic-device-id", "d"),
            ]

            #expect(CredentialManager().saveCookies(cookies) == false)
        }

        @Test(arguments: ["evil.com", "claude.ai.evil.com", "api.claude.ai", "anthropic.com"])
        func rejectsSessionKeyFromAnotherDomain(domain: String) {
            let cookies = [KeychainBackedTests.cookie("sessionKey", "secret", domain: domain)]

            #expect(CredentialManager().saveCookies(cookies) == false)
        }

        @Test
        func cookieNamesAreCaseSensitive() {
            let cookies = [KeychainBackedTests.cookie("SessionKey", "secret")]

            #expect(CredentialManager().saveCookies(cookies) == false)
        }
    }

    // MARK: - CredentialManager (ida e volta no Keychain)

    @MainActor
    @Suite("CredentialManager round-trip", .enabled("Já existe credencial salva no Keychain", KeychainBackedTests.keychainIsEmpty))
    struct CredentialManagerRoundTripTests {
        @Test
        func savesOnlyRequiredClaudeCookies() throws {
            let manager = CredentialManager()
            defer { _ = manager.deleteCookies() }

            let cookies = [
                KeychainBackedTests.cookie("sessionKey", "sk-123"),
                KeychainBackedTests.cookie("__cf_bm", "bm", domain: ".claude.ai"),
                KeychainBackedTests.cookie("anthropic-device-id", "device"),
                KeychainBackedTests.cookie("tracking", "nope"),
                KeychainBackedTests.cookie("cf_clearance", "other-site", domain: "evil.com"),
            ]
            let domains = Set(cookies.map(\.domain))
            try #require(domains.contains("claude.ai"))
            try #require(domains.contains(".claude.ai"))

            #expect(manager.saveCookies(cookies))

            let header = try #require(manager.getCookieHeader())
            let pairs = Set(header.components(separatedBy: "; "))
            #expect(pairs == ["sessionKey=sk-123", "__cf_bm=bm", "anthropic-device-id=device"])
        }

        @Test
        func savingAgainOverwritesThePreviousValue() {
            let manager = CredentialManager()
            defer { _ = manager.deleteCookies() }

            #expect(manager.saveCookies([KeychainBackedTests.cookie("sessionKey", "old")]))
            #expect(manager.saveCookies([KeychainBackedTests.cookie("sessionKey", "new")]))

            #expect(manager.getCookieHeader() == "sessionKey=new")
        }

        @Test
        func failedSaveKeepsThePreviousValue() {
            let manager = CredentialManager()
            defer { _ = manager.deleteCookies() }

            #expect(manager.saveCookies([KeychainBackedTests.cookie("sessionKey", "kept")]))
            #expect(manager.saveCookies([KeychainBackedTests.cookie("__cf_bm", "x")]) == false)

            #expect(manager.getCookieHeader() == "sessionKey=kept")
        }

        @Test
        func valuesAreSharedBetweenInstances() {
            defer { _ = CredentialManager().deleteCookies() }

            #expect(CredentialManager().saveCookies([KeychainBackedTests.cookie("sessionKey", "shared")]))

            #expect(CredentialManager().getCookieHeader() == "sessionKey=shared")
        }

        @Test
        func deleteRemovesTheCredential() {
            let manager = CredentialManager()
            #expect(manager.saveCookies([KeychainBackedTests.cookie("sessionKey", "temp")]))

            #expect(manager.deleteCookies())
            #expect(manager.getCookieHeader() == nil)
        }

        @Test
        func deleteSucceedsWhenNothingIsStored() {
            let manager = CredentialManager()

            #expect(manager.deleteCookies())
            #expect(manager.deleteCookies())
        }

        @Test
        func getReturnsNilWhenNothingIsStored() {
            #expect(CredentialManager().getCookieHeader() == nil)
        }
    }

    // MARK: - ClaudeAPIService

    @MainActor
    @Suite("ClaudeAPIService", .enabled("Já existe credencial salva no Keychain", KeychainBackedTests.keychainIsEmpty))
    struct ClaudeAPIServiceTests {
        @Test
        func throwsSessionNotFoundWithoutStoredCookies() async {
            await #expect {
                try await ClaudeAPIService().fetchOrganizations()
            } throws: { error in
                guard case ClaudeAPIError.sessionNotFound = error else {
                    return false
                }
                return true
            }
        }
    }
}
