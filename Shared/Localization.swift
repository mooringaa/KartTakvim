import Foundation

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case system, tr, en
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return T("Sistem", "System")
        case .tr: return "Türkçe"
        case .en: return "English"
        }
    }
}

enum L10n {
    static var language: AppLanguage = .system

    static var isTurkish: Bool {
        switch language {
        case .tr: return true
        case .en: return false
        case .system: return (Locale.preferredLanguages.first ?? "en").hasPrefix("tr")
        }
    }

    static var locale: Locale { Locale(identifier: isTurkish ? "tr_TR" : "en_US") }
}

/// Picks the Turkish or English string for the current app language.
func T(_ tr: String, _ en: String) -> String { L10n.isTurkish ? tr : en }
