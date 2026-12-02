import Foundation

struct CreditCard: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    /// nil = no statement (fixed plan), 0 = last day of month
    var statementDay: Int?
    /// 0 = last day of month
    var dueDay: Int
    var rule: String
    var isActive: Bool = true
}

extension CreditCard {
    static let maxCount = 10

    /// Optional sample set offered on first launch.
    static let samples: [CreditCard] = [
        .init(name: "Amex (USD – FRP)", statementDay: nil, dueDay: 2,  rule: "Sabit 62 USD"),
        .init(name: "Garanti Bonus",    statementDay: 25,  dueDay: 4,  rule: "Aktif harcama kartı"),
        .init(name: "Yapı Kredi Play",  statementDay: 29,  dueDay: 9,  rule: "Asgari (sıfırlanana kadar)"),
        .init(name: "QNB Bank",         statementDay: 0,   dueDay: 10, rule: "Asgari üstü / %20 asgari"),
        .init(name: "VakıfBank World",  statementDay: 6,   dueDay: 15, rule: "Tam taksit (1.646 TL)"),
        .init(name: "Ziraat Bankkart",  statementDay: 16,  dueDay: 28, rule: "Asgari"),
    ]

    static func dayLabel(_ d: Int) -> String {
        d == 0 ? T("Ayın son günü", "Last day of month") : T("Ayın \(d). günü", "Day \(d) of month")
    }
}

enum NotificationMode: String, Codable, CaseIterable, Identifiable {
    case daily
    case beforeAndOnDay
    var id: String { rawValue }
    var title: String {
        switch self {
        case .daily: return T("Her gün", "Daily")
        case .beforeAndOnDay: return T("Öncesi + günü", "Before + on day")
        }
    }
    var explanation: String {
        switch self {
        case .daily:
            return T("Her gün seçtiğin saatte bugünkü ve yaklaşan ödemelerin özeti gelir.",
                     "Every day at your chosen time you get a summary of today's and upcoming payments.")
        case .beforeAndOnDay:
            return T("Her kart için son ödemeden önce ve son ödeme gününde bildirim gelir.",
                     "For each card you're notified before the due date and on the due date.")
        }
    }
}

struct AppSettings: Codable, Equatable {
    var language: AppLanguage = .system
    var mode: NotificationMode = .beforeAndOnDay
    var hour: Int = 10
    var minute: Int = 0
    var daysBefore: Int = 2
    var applyHolidayShift: Bool = true
    var dailyLookahead: Int = 7
    /// Reminder to reinstall from Xcode before the signing profile expires
    var xcodeReminderEnabled: Bool = true
    var xcodeLeadMinutes: Int = 5

    static let leadOptions = [5, 30, 60, 1440]
    static func leadLabel(_ m: Int) -> String {
        switch m {
        case 1440: return T("1 gün", "1 day")
        case 60: return T("1 saat", "1 hour")
        default: return T("\(m) dk", "\(m) min")
        }
    }
}

struct PaymentOccurrence: Identifiable, Hashable {
    let card: CreditCard
    let dueDate: Date
    let nominalDueDate: Date
    let statementDate: Date?

    var id: String { "\(card.id.uuidString)-\(Int(dueDate.timeIntervalSince1970))" }
    var wasShifted: Bool { !PaymentCalendar.calendar.isDate(dueDate, inSameDayAs: nominalDueDate) }
    /// Earliest day a payment counts toward the statement: statement + 1 day
    var earliestPayDate: Date? { statementDate.map { $0.adding(days: 1) } }
}

/// Reads when this install's signing profile expires (7 days for a free Apple ID).
struct ProvisioningInfo {
    let expiration: Date?
    let isEstimate: Bool

    static func current() -> ProvisioningInfo {
        if let d = profileExpiration() { return .init(expiration: d, isEstimate: false) }
        #if targetEnvironment(simulator)
        return .init(expiration: nil, isEstimate: true)
        #else
        // Fallback: binary install time + 7 days
        if let url = Bundle.main.executableURL,
           let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
           let built = (attrs[.creationDate] ?? attrs[.modificationDate]) as? Date {
            return .init(expiration: built.addingTimeInterval(7 * 24 * 3600), isEstimate: true)
        }
        return .init(expiration: nil, isEstimate: true)
        #endif
    }

    private static func profileExpiration() -> Date? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex)
        else { return nil }
        let plistData = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any]
        else { return nil }
        return plist["ExpirationDate"] as? Date
    }
}
