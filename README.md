# Kart Takvimi / Card Calendar (iOS)

SwiftUI app with local notifications for credit-card due dates. Turkish + English. No server, no account.

## Install on your iPhone (Mac with Xcode 15+)

**Option A, plain Xcode**
1. Xcode › File › New › Project › iOS › App. Name: `KartTakvim`, Interface: SwiftUI, Language: Swift.
2. Delete the generated `ContentView.swift` and `KartTakvimApp.swift`.
3. Drag all `.swift` files from `KartTakvim/` into the project (tick "Copy items if needed").
4. Deployment target: iOS 17.0+.
5. Signing & Capabilities › Team: your Apple ID.
6. Select your iPhone and press ▶︎ Run. On the phone: Settings › General › VPN & Device Management › trust your developer certificate.

**Option B, XcodeGen:** `brew install xcodegen && xcodegen`, then open `KartTakvim.xcodeproj`.

## Project layout
- `KartTakvim/` app, `KartTakvimWidget/` widget extension, `Shared/` code used by both.

## Features
- Language: System / Türkçe / English (Settings or first launch).
- Up to 10 cards, any dates: due day 1–31 or "last day", optional statement day, rule/amount text, active toggle.
- First launch: start empty or with 6 editable sample cards.
- Payment notifications: **Daily** summary, or **Before + on day**, at your chosen time.
- **Xcode reinstall reminder**: reads the real expiry date of the app's signing profile and notifies you 5 min (or 30 min / 1 h / 1 day) before it. With a free Apple ID that's every 7 days. After reinstalling, the new date is picked up automatically.
- **3 widgets:** *Next Payment* (small/medium), *Upcoming Payments* (medium/large) and *Lock Screen* (circular/rectangular/inline). Card data is shared with the widgets through the App Group `group.com.karttakvim.app.q7m3x9`.
- Weekend / Turkish public holiday shift (religious holidays for 2026–2027 are in `PaymentCalendar.swift`).
- Payment window (statement + 1 day → due date) and a warning if a reminder fires before the statement.

iOS allows 64 pending notifications per app: 1 is kept for the Xcode reminder; 10 cards × 3 months × 2 = 60 fit. Daily mode schedules ~60 days ahead; opening the app refreshes it.
