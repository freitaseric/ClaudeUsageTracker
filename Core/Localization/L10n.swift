import Foundation

/// Localização em tempo de execução, independente do idioma do sistema.
///
/// As views SwiftUI usam o `Locale` do ambiente (ver `AppSettings.locale`); strings
/// montadas fora de views (notificações, menu de contexto, textos formatados) passam por aqui.
enum L10n {
    nonisolated static let languageKey = "appLanguage"
    nonisolated static let systemValue = "system"

    /// Código de idioma efetivo (`pt-BR` ou `en`).
    nonisolated static var languageCode: String {
        let stored = UserDefaults.standard.string(forKey: languageKey) ?? systemValue
        if stored != systemValue, Bundle.main.localizations.contains(stored) {
            return stored
        }
        return Bundle.preferredLocalizations(from: Bundle.main.localizations).first ?? "pt-BR"
    }

    nonisolated static var locale: Locale {
        Locale(identifier: languageCode)
    }

    /// Bundle do idioma escolhido; `nil` para o idioma-fonte (pt-BR), cujas chaves já são o texto.
    nonisolated private static var bundle: Bundle? {
        Bundle.main.path(forResource: languageCode, ofType: "lproj").flatMap(Bundle.init(path:))
    }

    nonisolated static func string(_ key: String) -> String {
        bundle?.localizedString(forKey: key, value: key, table: nil) ?? key
    }

    nonisolated static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), locale: locale, arguments: arguments)
    }
}
