import WidgetKit
import SwiftUI

@main
struct KartTakvimWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextPaymentWidget()
        UpcomingPaymentsWidget()
        LockScreenPaymentWidget()
    }
}

// MARK: - 1. Next payment (small / medium)

struct NextPaymentWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextPayment", provider: PaymentProvider()) { entry in
            NextPaymentView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(T("Sıradaki Ödeme", "Next Payment"))
        .description(T("En yakın kart ödemesi ve kalan gün.", "Your nearest card payment and days left."))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct NextPaymentView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PaymentEntry

    var body: some View {
        if let first = entry.payments.first {
            if family == .systemMedium {
                HStack(spacing: 14) {
                    NextPaymentHero(payment: first, reference: entry.date)
                    Divider()
                    VStack(alignment: .leading, spacing: 8) {
                        Text(T("Sonra", "After that")).font(.caption2.bold()).foregroundStyle(.secondary)
                        ForEach(Array(entry.payments.dropFirst().prefix(3)), id: \.id) { p in
                            PaymentRowCompact(payment: p, reference: entry.date)
                        }
                        Spacer(minLength: 0)
                    }
                }
            } else {
                NextPaymentHero(payment: first, reference: entry.date)
            }
        } else {
            EmptyWidgetView()
        }
    }
}

struct NextPaymentHero: View {
    let payment: PaymentOccurrence
    let reference: Date

    var body: some View {
        let d = PaymentCalendar.daysBetween(reference, payment.dueDate)
        VStack(alignment: .leading, spacing: 4) {
            Label(T("Sıradaki", "Next up"), systemImage: "creditcard.fill")
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            Text(payment.card.name)
                .font(.headline)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(d <= 1 ? Fmt.relative(d) : "\(d)")
                    .font(.system(size: d <= 1 ? 26 : 40, weight: .bold, design: .rounded))
                    .foregroundStyle(WidgetStyle.color(d))
                    .minimumScaleFactor(0.6)
                if d > 1 {
                    Text(T("gün", "days")).font(.subheadline.bold()).foregroundStyle(.secondary)
                }
            }
            Text(Fmt.day(payment.dueDate) + (payment.wasShifted ? " *" : ""))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 2. Upcoming list (medium / large)

struct UpcomingPaymentsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UpcomingPayments", provider: PaymentProvider()) { entry in
            UpcomingPaymentsView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName(T("Yaklaşan Ödemeler", "Upcoming Payments"))
        .description(T("Tüm kartların sıradaki ödemeleri, tarihe göre.", "Every card's next payment, sorted by date."))
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct UpcomingPaymentsView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PaymentEntry

    private var rowCount: Int { family == .systemLarge ? 8 : 3 }

    var body: some View {
        if entry.payments.isEmpty {
            EmptyWidgetView()
        } else {
            VStack(alignment: .leading, spacing: family == .systemLarge ? 10 : 6) {
                HStack {
                    Label(T("Yaklaşan ödemeler", "Upcoming payments"), systemImage: "calendar")
                        .font(.caption.bold())
                    Spacer()
                    Text(T("\(entry.payments.count) kart", "\(entry.payments.count) cards"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(entry.payments.prefix(rowCount)), id: \.id) { p in
                    PaymentRowCompact(payment: p, reference: entry.date)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

// MARK: - 3. Lock screen (circular / rectangular / inline)

struct LockScreenPaymentWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockScreenPayment", provider: PaymentProvider()) { entry in
            LockScreenPaymentView(entry: entry)
                .containerBackground(for: .widget) { AccessoryWidgetBackground() }
        }
        .configurationDisplayName(T("Kilit Ekranı", "Lock Screen"))
        .description(T("Sıradaki ödemeye kalan gün, kilit ekranında.", "Days until your next payment, on the Lock Screen."))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct LockScreenPaymentView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PaymentEntry

    var body: some View {
        if let p = entry.payments.first {
            let d = PaymentCalendar.daysBetween(entry.date, p.dueDate)
            switch family {
            case .accessoryCircular:
                VStack(spacing: 0) {
                    Image(systemName: "creditcard.fill").font(.system(size: 11))
                    Text(d == 0 ? "!" : "\(d)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text(d == 0 ? T("bugün", "today") : T("gün", "days"))
                        .font(.system(size: 9, weight: .semibold))
                }
            case .accessoryInline:
                Label("\(p.card.name) · \(Fmt.relative(d))", systemImage: "creditcard")
            default:
                VStack(alignment: .leading, spacing: 1) {
                    Label(p.card.name, systemImage: "creditcard.fill")
                        .font(.headline)
                        .lineLimit(1)
                    Text("\(Fmt.relative(d)) · \(Fmt.short(p.dueDate))")
                        .font(.caption)
                    if let next = entry.payments.dropFirst().first {
                        Text(T("Sonra: ", "Then: ") + next.card.name)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            Text(T("Kart yok", "No cards"))
        }
    }
}

// MARK: - Shared pieces

struct PaymentRowCompact: View {
    let payment: PaymentOccurrence
    let reference: Date

    var body: some View {
        let d = PaymentCalendar.daysBetween(reference, payment.dueDate)
        HStack(spacing: 8) {
            Circle().fill(WidgetStyle.color(d)).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 0) {
                Text(payment.card.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(Fmt.day(payment.dueDate) + (payment.card.rule.isEmpty ? "" : " · \(payment.card.rule)"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(Fmt.relative(d))
                .font(.caption.bold())
                .foregroundStyle(WidgetStyle.color(d))
        }
    }
}

struct EmptyWidgetView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "creditcard").font(.title2).foregroundStyle(.secondary)
            Text(T("Uygulamada kart ekle", "Add a card in the app"))
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
