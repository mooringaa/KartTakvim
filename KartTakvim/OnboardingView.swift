import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "creditcard.and.123")
                .font(.system(size: 64))
                .foregroundStyle(.tint)
            Text(T("Kart Takvimi", "Card Calendar")).font(.largeTitle.bold())
            Text(T("Kredi kartı son ödeme günlerini unutma. En fazla 10 kart ekle, istediğin gibi bildirim al.",
                   "Never miss a credit card due date. Add up to 10 cards and get notified your way."))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)

            Picker(T("Dil", "Language"), selection: $store.settings.language) {
                ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 32)

            Spacer()

            VStack(spacing: 12) {
                Button {
                    store.finishOnboarding(loadSamples: false)
                } label: {
                    Text(T("Kendi kartlarımı ekleyeceğim", "I'll add my own cards"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button {
                    store.finishOnboarding(loadSamples: true)
                } label: {
                    Text(T("Örnek 6 kartla başla (düzenlenebilir)", "Start with 6 sample cards (editable)"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
    }
}
