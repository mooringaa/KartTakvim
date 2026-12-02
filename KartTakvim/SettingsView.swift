import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDeleteAll = false
    @State private var confirmSamples = false

    private var timeBinding: Binding<Date> {
        Binding {
            PaymentCalendar.calendar.date(
                from: DateComponents(hour: store.settings.hour, minute: store.settings.minute)) ?? Date()
        } set: { newValue in
            let c = PaymentCalendar.calendar.dateComponents([.hour, .minute], from: newValue)
            store.settings.hour = c.hour ?? 10
            store.settings.minute = c.minute ?? 0
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(T("Dil", "Language")) {
                    Picker(T("Dil", "Language"), selection: $store.settings.language) {
                        ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Picker(T("Bildirim türü", "Notification type"), selection: $store.settings.mode) {
                        ForEach(NotificationMode.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Text(store.settings.mode.explanation)
                        .font(.footnote).foregroundStyle(.secondary)
                } header: { Text(T("Ödeme bildirimleri", "Payment notifications")) }

                Section(T("Zamanlama", "Timing")) {
                    DatePicker(T("Bildirim saati", "Notification time"),
                               selection: timeBinding, displayedComponents: .hourAndMinute)
                        .environment(\.locale, L10n.locale)

                    if store.settings.mode == .beforeAndOnDay {
                        Stepper(value: $store.settings.daysBefore, in: 0...10) {
                            Text(store.settings.daysBefore == 0
                                 ? T("Sadece ödeme günü", "Only on the due date")
                                 : T("\(store.settings.daysBefore) gün önce + ödeme günü",
                                     "\(store.settings.daysBefore) days before + due date"))
                        }
                    } else {
                        Stepper(value: $store.settings.dailyLookahead, in: 1...31) {
                            Text(T("Önümüzdeki \(store.settings.dailyLookahead) günü göster",
                                   "Show the next \(store.settings.dailyLookahead) days"))
                        }
                    }
                }

                Section {
                    Toggle(T("Hafta sonu / tatil kayması", "Weekend / holiday shift"),
                           isOn: $store.settings.applyHolidayShift)
                } footer: {
                    Text(T("Kesim veya son ödeme günü hafta sonuna ya da resmi tatile denk gelirse sonraki iş gününe kaydırılır. Kesin tarih için ekstreni kontrol et.",
                           "If a statement or due date falls on a weekend or Turkish public holiday, it moves to the next business day. Check your statement for the exact date."))
                }

                Section {
                    Toggle(T("Xcode yeniden yükleme hatırlatıcısı", "Xcode reinstall reminder"),
                           isOn: $store.settings.xcodeReminderEnabled)
                    if store.settings.xcodeReminderEnabled {
                        Picker(T("Ne kadar önce", "How early"), selection: $store.settings.xcodeLeadMinutes) {
                            ForEach(AppSettings.leadOptions, id: \.self) { Text(AppSettings.leadLabel($0)).tag($0) }
                        }
                        if let exp = store.provisioning.expiration {
                            LabeledContent(T("İmza bitişi", "Signature expires"),
                                           value: Fmt.dateTime(exp) + (store.provisioning.isEstimate ? " *" : ""))
                        } else {
                            Text(T("Simülatörde kullanılamaz.", "Not available in the Simulator."))
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Xcode")
                } footer: {
                    Text(T("Ücretsiz Apple ID ile yüklenen uygulama 7 gün sonra açılmaz. Bitişten önce bildirim alırsın; Xcode'dan yeniden yükleyince yeni tarih otomatik okunur.",
                           "Apps installed with a free Apple ID stop opening after 7 days. You'll be notified before that; after you reinstall from Xcode, the new date is picked up automatically."))
                }

                Section {
                    Button(T("Test bildirimi gönder (5 sn)", "Send test notification (5 s)")) {
                        Task { await NotificationManager.shared.sendTest() }
                    }
                    Button(T("Bildirimleri yeniden planla", "Reschedule notifications")) {
                        Task { await store.reschedule() }
                    }
                    LabeledContent(T("Planlanan bildirim", "Scheduled notifications"), value: "\(store.pendingCount)")
                }

                Section(T("Kartlar", "Cards")) {
                    Button(T("Örnek kartları yükle", "Load sample cards")) { confirmSamples = true }
                    Button(T("Tüm kartları sil", "Delete all cards"), role: .destructive) { confirmDeleteAll = true }
                }
            }
            .navigationTitle(T("Ayarlar", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(T("Bitti", "Done")) { dismiss() } }
            }
            .confirmationDialog(T("Mevcut kartlar silinip 6 örnek kart yüklensin mi?",
                                  "Replace your cards with the 6 sample cards?"),
                                isPresented: $confirmSamples, titleVisibility: .visible) {
                Button(T("Yükle", "Load"), role: .destructive) { store.loadSamples() }
            }
            .confirmationDialog(T("Tüm kartlar silinsin mi?", "Delete all cards?"),
                                isPresented: $confirmDeleteAll, titleVisibility: .visible) {
                Button(T("Sil", "Delete"), role: .destructive) { store.deleteAll() }
            }
        }
    }
}
