import Foundation
import UserNotifications

@MainActor
final class NotificationManager {
    static let shared = NotificationManager()
    private let center = UNUserNotificationCenter.current()

    /// iOS keeps at most 64 pending local notifications per app.
    private let iosLimit = 64
    private let dailyHorizonDays = 60

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func isAuthorized() async -> Bool {
        let s = await center.notificationSettings()
        return s.authorizationStatus == .authorized || s.authorizationStatus == .provisional
    }

    func pendingCount() async -> Int {
        await center.pendingNotificationRequests().count
    }

    func sendTest() async {
        let content = UNMutableNotificationContent()
        content.title = T("💳 Kart Takvimi", "💳 Card Calendar")
        content.body = T("Test bildirimi — bildirimler çalışıyor.", "Test notification — notifications are working.")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: "test", content: content, trigger: trigger))
    }

    func reschedule(cards: [CreditCard], settings: AppSettings, provisioning: ProvisioningInfo) async {
        center.removeAllPendingNotificationRequests()

        // 1) Xcode reinstall reminder (always gets a slot)
        var reserved = 0
        if settings.xcodeReminderEnabled, let exp = provisioning.expiration {
            let at = exp.addingTimeInterval(-Double(settings.xcodeLeadMinutes) * 60)
            let interval = at.timeIntervalSinceNow
            if interval > 1 {
                let lead = AppSettings.leadLabel(settings.xcodeLeadMinutes)
                let content = UNMutableNotificationContent()
                content.title = T("🛠 Xcode'dan yeniden yükle", "🛠 Reinstall from Xcode")
                content.body = T(
                    "Uygulamanın imzası \(lead) içinde (\(Fmt.dateTime(exp))) sona eriyor. iPhone'u Mac'e bağla ve Xcode'da ▶︎ Run'a bas.",
                    "The app's signature expires in \(lead) (\(Fmt.dateTime(exp))). Connect your iPhone to your Mac and press ▶︎ Run in Xcode.")
                content.sound = .default
                content.interruptionLevel = .timeSensitive
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: "xcode-expiry", content: content, trigger: trigger))
                reserved = 1
            }
        }

        // 2) Payment notifications
        let active = cards.filter(\.isActive)
        guard !active.isEmpty else { return }

        let items: [(Date, UNNotificationRequest)]
        switch settings.mode {
        case .beforeAndOnDay: items = beforeAndOnDayRequests(active, settings)
        case .daily:          items = dailyRequests(active, settings)
        }
        for (_, request) in items.sorted(by: { $0.0 < $1.0 }).prefix(iosLimit - reserved) {
            try? await center.add(request)
        }
    }

    // MARK: - Builders

    private func fireDate(on day: Date, _ s: AppSettings) -> Date? {
        let cal = PaymentCalendar.calendar
        var c = cal.dateComponents([.year, .month, .day], from: day)
        c.hour = s.hour
        c.minute = s.minute
        guard let d = cal.date(from: c), d > Date() else { return nil }
        return d
    }

    private func request(id: String, title: String, body: String, at date: Date) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = "kart-takvimi"
        let c = PaymentCalendar.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: c, repeats: false)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    private func beforeAndOnDayRequests(_ cards: [CreditCard], _ s: AppSettings) -> [(Date, UNNotificationRequest)] {
        var out: [(Date, UNNotificationRequest)] = []
        let shifted = T(" (tatil nedeniyle kaydı)", " (moved for weekend/holiday)")
        for card in cards {
            for occ in PaymentCalendar.upcoming(for: card, from: Date(), count: 3, shift: s.applyHolidayShift) {
                let shiftNote = occ.wasShifted ? shifted : ""

                if s.daysBefore > 0 {
                    let day = occ.dueDate.adding(days: -s.daysBefore)
                    if let at = fireDate(on: day, s) {
                        var body = T("Son ödeme \(Fmt.inDays(s.daysBefore)): \(Fmt.day(occ.dueDate))",
                                     "Payment due \(Fmt.inDays(s.daysBefore)): \(Fmt.day(occ.dueDate))") + shiftNote
                        if !card.rule.isEmpty { body += "\n\(card.rule)" }
                        if let earliest = occ.earliestPayDate {
                            if day < earliest {
                                body += T("\n⚠️ Kesim henüz olmadı — \(Fmt.short(earliest)) veya sonrasında öde.",
                                          "\n⚠️ Statement not out yet — pay on or after \(Fmt.short(earliest)).")
                            } else {
                                body += T("\nÖdeme penceresi: ", "\nPayment window: ")
                                    + "\(Fmt.short(earliest)) – \(Fmt.short(occ.dueDate))"
                            }
                        }
                        out.append((at, request(id: "before-\(occ.id)", title: "💳 \(card.name)", body: body, at: at)))
                    }
                }

                if let at = fireDate(on: occ.dueDate, s) {
                    var body = T("Bugün son ödeme günü!", "Payment is due today!") + shiftNote
                    if !card.rule.isEmpty { body += "\n\(card.rule)" }
                    out.append((at, request(id: "due-\(occ.id)", title: "⏰ \(card.name)", body: body, at: at)))
                }
            }
        }
        return out
    }

    private func dailyRequests(_ cards: [CreditCard], _ s: AppSettings) -> [(Date, UNNotificationRequest)] {
        let today = PaymentCalendar.calendar.startOfDay(for: Date())
        let all = cards.flatMap {
            PaymentCalendar.upcoming(for: $0, from: today, count: 4, shift: s.applyHolidayShift)
        }.sorted { $0.dueDate < $1.dueDate }

        var out: [(Date, UNNotificationRequest)] = []
        let horizon = min(dailyHorizonDays, iosLimit - 2)
        for offset in 0..<horizon {
            let day = today.adding(days: offset)
            guard let at = fireDate(on: day, s) else { continue }

            let future = all.filter { $0.dueDate >= day }
            let dueToday = future.filter { PaymentCalendar.calendar.isDate($0.dueDate, inSameDayAs: day) }
            let soon = future.filter {
                let d = PaymentCalendar.daysBetween(day, $0.dueDate)
                return d > 0 && d <= s.dailyLookahead
            }

            var lines: [String] = []
            if !dueToday.isEmpty {
                let names = dueToday.map { $0.card.rule.isEmpty ? $0.card.name : "\($0.card.name) (\($0.card.rule))" }
                lines.append(T("🔴 Bugün: ", "🔴 Today: ") + names.joined(separator: ", "))
            }
            for occ in soon {
                let d = PaymentCalendar.daysBetween(day, occ.dueDate)
                lines.append("• \(occ.card.name) – \(Fmt.inDays(d)) (\(Fmt.short(occ.dueDate)))")
            }
            if lines.isEmpty, let next = future.first {
                let d = PaymentCalendar.daysBetween(day, next.dueDate)
                lines.append(T("Yakın ödeme yok. Sıradaki: ", "No payments soon. Next: ")
                             + "\(next.card.name) – \(Fmt.inDays(d)) (\(Fmt.short(next.dueDate)))")
            }
            if offset == horizon - 1 {
                lines.append(T("ℹ️ Bildirimlerin devam etmesi için uygulamayı aç.",
                               "ℹ️ Open the app to keep notifications coming."))
            }

            let title = dueToday.isEmpty
                ? T("💳 Kart Takvimi", "💳 Card Calendar") + " · \(Fmt.short(day))"
                : T("⏰ Bugün ödeme var", "⏰ Payment due today") + " · \(Fmt.short(day))"
            out.append((at, request(id: "daily-\(Int(day.timeIntervalSince1970))", title: title,
                                    body: lines.joined(separator: "\n"), at: at)))
        }
        return out
    }
}
