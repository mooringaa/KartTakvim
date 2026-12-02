import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showSettings = false
    @State private var editingCard: CreditCard?

    var body: some View {
        NavigationStack {
            List {
                if !store.authorized {
                    Section {
                        Label(T("Bildirimler kapalı. Ayarlar'dan aç.", "Notifications are off. Turn them on in Settings."),
                              systemImage: "bell.slash.fill")
                            .foregroundStyle(.orange)
                        Button(T("Ayarları Aç", "Open Settings")) {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                }

                if store.settings.xcodeReminderEnabled, let exp = store.provisioning.expiration {
                    Section {
                        XcodeExpiryRow(expiration: exp, isEstimate: store.provisioning.isEstimate)
                    }
                }

                Section {
                    if store.cards.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(T("Henüz kart yok", "No cards yet")).font(.headline)
                            Text(T("Sağ üstteki + ile en fazla 10 kart ekleyebilirsin.",
                                   "Tap + to add up to 10 cards."))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                    }
                    ForEach(store.nextPayments) { occ in
                        Button { editingCard = occ.card } label: { PaymentRow(occ: occ) }
                            .buttonStyle(.plain)
                    }
                } header: {
                    HStack {
                        Text(T("Yaklaşan ödemeler", "Upcoming payments"))
                        Spacer()
                        Text("\(store.cards.count)/\(CreditCard.maxCount)")
                    }
                } footer: {
                    if !store.cards.isEmpty {
                        Text(T("Ödemenin ekstreye sayılması için kesimden en az 1 gün sonra öde.",
                               "Pay at least 1 day after the statement date so it counts on that statement."))
                    }
                }

                let inactive = store.cards.filter { !$0.isActive }
                if !inactive.isEmpty {
                    Section(T("Pasif kartlar", "Inactive cards")) {
                        ForEach(inactive) { card in
                            Button(card.name) { editingCard = card }.foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    HStack {
                        Image(systemName: "bell.badge")
                        Text(store.settings.mode.title)
                        Spacer()
                        Text(String(format: "%02d:%02d", store.settings.hour, store.settings.minute))
                            .foregroundStyle(.secondary)
                    }
                    Text(T("\(store.pendingCount) bildirim planlandı", "\(store.pendingCount) notifications scheduled"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(T("Kart Takvimi", "Card Calendar"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editingCard = CreditCard(name: "", statementDay: 1, dueDay: 10, rule: "")
                    } label: { Image(systemName: "plus") }
                    .disabled(!store.canAddCard)
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(item: $editingCard) { card in CardEditView(card: card) }
            .fullScreenCover(isPresented: $store.needsOnboarding) { OnboardingView() }
        }
    }
}

struct XcodeExpiryRow: View {
    let expiration: Date
    let isEstimate: Bool

    var body: some View {
        let hours = Int(expiration.timeIntervalSinceNow / 3600)
        let color: Color = hours < 24 ? .red : (hours < 48 ? .orange : .secondary)
        HStack(spacing: 12) {
            Image(systemName: "hammer.fill").foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(T("İmza bitişi", "Signature expires")).font(.subheadline.bold())
                Text(Fmt.dateTime(expiration) + (isEstimate ? T(" (tahmini)", " (estimated)") : ""))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(hours < 0 ? T("Doldu", "Expired")
                 : hours < 24 ? T("\(hours) sa", "\(hours) h")
                 : Fmt.relative(hours / 24))
                .font(.subheadline.bold()).foregroundStyle(color)
        }
    }
}

struct PaymentRow: View {
    let occ: PaymentOccurrence
    private var daysLeft: Int { PaymentCalendar.daysBetween(Date(), occ.dueDate) }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(occ.card.name).font(.headline)
                if !occ.card.rule.isEmpty {
                    Text(occ.card.rule).font(.subheadline).foregroundStyle(.secondary)
                }
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                    Text(T("Son ödeme: ", "Due: ") + Fmt.day(occ.dueDate))
                    if occ.wasShifted {
                        Text(T("(kaydı)", "(shifted)")).foregroundStyle(.orange)
                    }
                }
                .font(.caption)
                if let earliest = occ.earliestPayDate, let st = occ.statementDate {
                    Text(T("Kesim ", "Statement ") + Fmt.short(st) + " · "
                         + T("Öde: ", "Pay: ") + "\(Fmt.short(earliest)) – \(Fmt.short(occ.dueDate))")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text(T("Sabit plan", "Fixed plan")).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(Fmt.relative(daysLeft))
                .font(.subheadline.bold())
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(badgeColor.opacity(0.18), in: Capsule())
                .foregroundStyle(badgeColor)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private var badgeColor: Color {
        switch daysLeft {
        case ...0: return .red
        case 1...3: return .orange
        default: return .green
        }
    }
}
