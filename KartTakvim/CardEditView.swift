import SwiftUI

struct CardEditView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: CreditCard
    @State private var hasStatement: Bool
    @State private var statementDay: Int
    private let isNew: Bool

    init(card: CreditCard) {
        _draft = State(initialValue: card)
        _hasStatement = State(initialValue: card.statementDay != nil)
        _statementDay = State(initialValue: card.statementDay ?? 1)
        isNew = card.name.isEmpty
    }

    private var finalCard: CreditCard {
        var c = draft
        c.name = c.name.trimmingCharacters(in: .whitespaces)
        c.statementDay = hasStatement ? statementDay : nil
        return c
    }

    private var preview: [PaymentOccurrence] {
        PaymentCalendar.upcoming(for: finalCard, from: Date(), count: 3, shift: store.settings.applyHolidayShift)
    }

    @ViewBuilder
    private func dayPicker(_ title: String, selection: Binding<Int>) -> some View {
        Picker(title, selection: selection) {
            Text(T("Ayın son günü", "Last day of month")).tag(0)
            ForEach(1...31, id: \.self) { Text("\($0)").tag($0) }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(T("Kart", "Card")) {
                    TextField(T("Kart adı", "Card name"), text: $draft.name)
                    TextField(T("Ödeme kuralı / tutar (ör. Asgari)", "Payment rule / amount (e.g. Minimum)"),
                              text: $draft.rule)
                    Toggle(T("Aktif", "Active"), isOn: $draft.isActive)
                }

                Section {
                    dayPicker(T("Son ödeme günü", "Due day"), selection: $draft.dueDay)
                    Toggle(T("Hesap kesim tarihi var", "Has a statement date"), isOn: $hasStatement)
                    if hasStatement {
                        dayPicker(T("Hesap kesim günü", "Statement day"), selection: $statementDay)
                    }
                } header: {
                    Text(T("Tarihler", "Dates"))
                } footer: {
                    Text(T("29–31 seçilirse kısa aylarda ayın son günü kullanılır.",
                           "If you pick 29–31, the last day is used in shorter months."))
                }

                Section(T("Sonraki 3 ödeme", "Next 3 payments")) {
                    ForEach(preview) { occ in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Fmt.day(occ.dueDate) + (occ.wasShifted ? T("  (kaydı)", "  (shifted)") : ""))
                            if let e = occ.earliestPayDate {
                                Text(T("En erken ödeme: ", "Earliest payment: ") + Fmt.day(e))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !isNew {
                    Section {
                        Button(T("Kartı sil", "Delete card"), role: .destructive) {
                            store.delete(draft.id)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? T("Yeni kart", "New card") : draft.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T("Vazgeç", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(T("Kaydet", "Save")) {
                        store.upsert(finalCard)
                        dismiss()
                    }
                    .disabled(finalCard.name.isEmpty || (isNew && !store.canAddCard))
                }
            }
        }
    }
}
