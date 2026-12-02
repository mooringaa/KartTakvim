import Foundation
import SwiftUI

@MainActor
final class AppStore: ObservableObject {
    private enum Keys {
        static let cards = "cards.v2"
        static let settings = "settings.v2"
        static let onboarded = "onboarded.v2"
    }

    @Published var cards: [CreditCard] { didSet { persistAndReschedule() } }
    @Published var settings: AppSettings {
        didSet {
            L10n.language = settings.language
            persistAndReschedule()
        }
    }
    @Published var authorized = false
    @Published var pendingCount = 0
    @Published var needsOnboarding: Bool
    @Published private(set) var provisioning = ProvisioningInfo.current()

    init() {
        let d = UserDefaults.standard
        let s = d.data(forKey: Keys.settings)
            .flatMap { try? JSONDecoder().decode(AppSettings.self, from: $0) } ?? AppSettings()
        L10n.language = s.language
        settings = s
        cards = d.data(forKey: Keys.cards)
            .flatMap { try? JSONDecoder().decode([CreditCard].self, from: $0) } ?? []
        needsOnboarding = !d.bool(forKey: Keys.onboarded)
    }

    var canAddCard: Bool { cards.count < CreditCard.maxCount }

    var nextPayments: [PaymentOccurrence] {
        PaymentCalendar.nextPayments(cards: cards, shift: settings.applyHolidayShift)
    }

    func finishOnboarding(loadSamples: Bool) {
        if loadSamples { cards = CreditCard.samples }
        UserDefaults.standard.set(true, forKey: Keys.onboarded)
        needsOnboarding = false
    }

    @discardableResult
    func upsert(_ card: CreditCard) -> Bool {
        if let i = cards.firstIndex(where: { $0.id == card.id }) {
            cards[i] = card
            return true
        }
        guard canAddCard else { return false }
        cards.append(card)
        return true
    }

    func delete(_ id: UUID) { cards.removeAll { $0.id == id } }
    func deleteAll() { cards = [] }
    func loadSamples() { cards = Array(CreditCard.samples.prefix(CreditCard.maxCount)) }

    func onAppear() async {
        provisioning = ProvisioningInfo.current()
        authorized = await NotificationManager.shared.isAuthorized()
        if !authorized {
            authorized = await NotificationManager.shared.requestAuthorization()
        }
        await reschedule()
    }

    func reschedule() async {
        guard authorized else { return }
        await NotificationManager.shared.reschedule(cards: cards, settings: settings, provisioning: provisioning)
        pendingCount = await NotificationManager.shared.pendingCount()
    }

    private func persistAndReschedule() {
        let d = UserDefaults.standard
        d.set(try? JSONEncoder().encode(cards), forKey: Keys.cards)
        d.set(try? JSONEncoder().encode(settings), forKey: Keys.settings)
        Task { await reschedule() }
    }
}
