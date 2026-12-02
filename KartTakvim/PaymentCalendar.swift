import Foundation

enum PaymentCalendar {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = 2
        return c
    }()

    // Fixed Turkish public holidays (MM-dd)
    static let fixedHolidays: Set<String> = [
        "01-01", "04-23", "05-01", "05-19", "07-15", "08-30", "10-29",
    ]

    // Religious holidays (yyyy-MM-dd) — they move every year; add new years here.
    static let movableHolidays: Set<String> = [
        // 2026 Ramazan Bayramı / Kurban Bayramı
        "2026-03-20", "2026-03-21", "2026-03-22",
        "2026-05-27", "2026-05-28", "2026-05-29", "2026-05-30",
        // 2027 (verify against the Diyanet calendar)
        "2027-03-09", "2027-03-10", "2027-03-11",
        "2027-05-16", "2027-05-17", "2027-05-18", "2027-05-19",
    ]

    static func isBusinessDay(_ date: Date) -> Bool {
        if calendar.isDateInWeekend(date) { return false }
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        let md = String(format: "%02d-%02d", c.month!, c.day!)
        let ymd = String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
        return !fixedHolidays.contains(md) && !movableHolidays.contains(ymd)
    }

    static func nextBusinessDay(onOrAfter date: Date) -> Date {
        var d = date
        var n = 0
        while !isBusinessDay(d) && n < 14 { d = d.adding(days: 1); n += 1 }
        return d
    }

    /// day 0 = last day; 29–31 round down to the last day in short months
    static func date(day: Int, year: Int, month: Int) -> Date {
        var comps = DateComponents(year: year, month: month, day: 1, hour: 12)
        let first = calendar.date(from: comps)!
        let count = calendar.range(of: .day, in: .month, for: first)!.count
        comps.day = (day <= 0) ? count : min(day, count)
        return calendar.startOfDay(for: calendar.date(from: comps)!)
    }

    static func occurrence(for card: CreditCard, year: Int, month: Int, shift: Bool) -> PaymentOccurrence {
        let nominalDue = date(day: card.dueDay, year: year, month: month)
        let due = shift ? nextBusinessDay(onOrAfter: nominalDue) : nominalDue

        var statement: Date? = nil
        if let sDay = card.statementDay {
            // A statement day on/after the due day belongs to the previous month
            let dueValue = card.dueDay == 0 ? 31 : card.dueDay
            let previousMonth = (sDay == 0 || sDay >= dueValue)
            let base = previousMonth ? calendar.date(byAdding: .month, value: -1, to: nominalDue)! : nominalDue
            let c = calendar.dateComponents([.year, .month], from: base)
            let nominalStatement = date(day: sDay, year: c.year!, month: c.month!)
            statement = shift ? nextBusinessDay(onOrAfter: nominalStatement) : nominalStatement
        }
        return PaymentOccurrence(card: card, dueDate: due, nominalDueDate: nominalDue, statementDate: statement)
    }

    static func upcoming(for card: CreditCard, from: Date, count: Int, shift: Bool) -> [PaymentOccurrence] {
        let start = calendar.startOfDay(for: from)
        var result: [PaymentOccurrence] = []
        for offset in -1...(count + 1) {
            let m = calendar.date(byAdding: .month, value: offset, to: start)!
            let c = calendar.dateComponents([.year, .month], from: m)
            let occ = occurrence(for: card, year: c.year!, month: c.month!, shift: shift)
            if occ.dueDate >= start { result.append(occ) }
        }
        return Array(result.sorted { $0.dueDate < $1.dueDate }.prefix(count))
    }

    static func nextPayments(cards: [CreditCard], from: Date = Date(), shift: Bool) -> [PaymentOccurrence] {
        cards.filter(\.isActive)
            .compactMap { upcoming(for: $0, from: from, count: 1, shift: shift).first }
            .sorted { $0.dueDate < $1.dueDate }
    }

    static func daysBetween(_ a: Date, _ b: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: a), to: calendar.startOfDay(for: b)).day ?? 0
    }
}

extension Date {
    func adding(days: Int) -> Date {
        PaymentCalendar.calendar.date(byAdding: .day, value: days, to: self)!
    }
}

enum Fmt {
    private static func format(_ d: Date, _ template: String) -> String {
        let f = DateFormatter()
        f.locale = L10n.locale
        f.timeZone = PaymentCalendar.calendar.timeZone
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: d)
    }
    static func day(_ d: Date) -> String { format(d, "EEE d MMM") }
    static func short(_ d: Date) -> String { format(d, "d MMM") }
    static func dateTime(_ d: Date) -> String { format(d, "EEE d MMM HH:mm") }

    /// Badge text: Today / Tomorrow / 5 days
    static func relative(_ days: Int) -> String {
        switch days {
        case 0: return T("Bugün", "Today")
        case 1: return T("Yarın", "Tomorrow")
        case let n where n < 0: return T("\(-n) gün geçti", "\(-n) days ago")
        default: return T("\(days) gün", "\(days) days")
        }
    }

    /// Sentence text: "2 gün sonra" / "in 2 days"
    static func inDays(_ days: Int) -> String {
        switch days {
        case 0: return T("bugün", "today")
        case 1: return T("yarın", "tomorrow")
        default: return T("\(days) gün sonra", "in \(days) days")
        }
    }
}
