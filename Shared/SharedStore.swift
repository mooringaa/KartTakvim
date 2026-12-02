import Foundation

/// Card data shared between the app and its widgets through an App Group.
enum SharedStore {
    static let appGroup = "group.com.karttakvim.app.q7m3x9"
    static let cardsKey = "cards.v2"
    static let settingsKey = "settings.v2"

    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static func loadCards() -> [CreditCard]? { decode([CreditCard].self, key: cardsKey) }
    static func loadSettings() -> AppSettings? { decode(AppSettings.self, key: settingsKey) }

    static func save(cards: [CreditCard], settings: AppSettings) {
        let e = JSONEncoder()
        defaults.set(try? e.encode(cards), forKey: cardsKey)
        defaults.set(try? e.encode(settings), forKey: settingsKey)
    }

    /// Reads the App Group first, then falls back to the app's old private storage (migration).
    private static func decode<T: Decodable>(_ type: T.Type, key: String) -> T? {
        let data = defaults.data(forKey: key) ?? UserDefaults.standard.data(forKey: key)
        return data.flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
}
