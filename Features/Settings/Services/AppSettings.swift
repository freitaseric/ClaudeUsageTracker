import Combine
import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case portuguese = "pt-BR"
    case english = "en"

    var id: String { rawValue }
}

/// Preferências do usuário, persistidas em `UserDefaults`.
@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    static let refreshIntervals: [TimeInterval] = [60, 120, 300, 600, 900, 1_800]

    private let defaults: UserDefaults

    @Published var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: L10n.languageKey) }
    }

    @Published var hotKeyEnabled: Bool {
        didSet { defaults.set(hotKeyEnabled, forKey: "hotKeyEnabled") }
    }

    @Published var hotKeyShortcut: HotKeyShortcut {
        didSet {
            if let data = try? JSONEncoder().encode(hotKeyShortcut) {
                defaults.set(data, forKey: "hotKeyShortcut")
            }
        }
    }

    @Published var refreshInterval: TimeInterval {
        didSet { defaults.set(refreshInterval, forKey: "refreshInterval") }
    }

    @Published var notificationsEnabled: Bool {
        didSet { defaults.set(notificationsEnabled, forKey: "notificationsEnabled") }
    }

    @Published var showPercentageInMenuBar: Bool {
        didSet { defaults.set(showPercentageInMenuBar, forKey: "showPercentageInMenuBar") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        language = defaults.string(forKey: L10n.languageKey).flatMap(AppLanguage.init) ?? .system
        hotKeyEnabled = defaults.object(forKey: "hotKeyEnabled") as? Bool ?? true
        hotKeyShortcut = defaults.data(forKey: "hotKeyShortcut")
            .flatMap { try? JSONDecoder().decode(HotKeyShortcut.self, from: $0) } ?? .default

        let interval = defaults.double(forKey: "refreshInterval")
        refreshInterval = interval > 0 ? interval : 300

        notificationsEnabled = defaults.object(forKey: "notificationsEnabled") as? Bool ?? true
        showPercentageInMenuBar = defaults.object(forKey: "showPercentageInMenuBar") as? Bool ?? true
    }

    /// Locale aplicado às views SwiftUI.
    var locale: Locale {
        L10n.locale
    }
}
