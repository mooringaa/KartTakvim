import WidgetKit
import SwiftUI

struct PaymentEntry: TimelineEntry {
    let date: Date
    /// Next payment of each active card, soonest first
    let payments: [PaymentOccurrence]

    static func sample(date: Date) -> PaymentEntry {
        PaymentEntry(date: date,
                     payments: PaymentCalendar.nextPayments(cards: CreditCard.samples, from: date, shift: true))
    }
}

struct PaymentProvider: TimelineProvider {
    func placeholder(in context: Context) -> PaymentEntry { .sample(date: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (PaymentEntry) -> Void) {
        let entry = makeEntry(for: Date())
        completion(context.isPreview && entry.payments.isEmpty ? .sample(date: Date()) : entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PaymentEntry>) -> Void) {
        // One entry now, then one at each midnight for a week so "days left" stays correct
        let today = PaymentCalendar.calendar.startOfDay(for: Date())
        var entries = [makeEntry(for: Date())]
        for i in 1...7 { entries.append(makeEntry(for: today.adding(days: i))) }
        completion(Timeline(entries: entries, policy: .after(today.adding(days: 7))))
    }

    private func makeEntry(for date: Date) -> PaymentEntry {
        let settings = SharedStore.loadSettings() ?? AppSettings()
        L10n.language = settings.language
        let cards = SharedStore.loadCards() ?? []
        return PaymentEntry(date: date,
                            payments: PaymentCalendar.nextPayments(cards: cards, from: date,
                                                                   shift: settings.applyHolidayShift))
    }
}

enum WidgetStyle {
    static func color(_ days: Int) -> Color {
        switch days {
        case ...0: return .red
        case 1...3: return .orange
        default: return .green
        }
    }
}
