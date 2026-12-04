# Shoniz Plus: Android app

Native Flutter app for [shonizplus.ir](https://shonizplus.ir). It talks to the existing Django REST API
(`/api/`, documented at `/api/docs/`). **No backend changes are needed.**

## Features (v1.1.0)

- **Shop:** home (slider, categories, discounts, bestsellers, new arrivals), categories, product page
  (variants, specs, rating), sorting and filters.
- **Offline catalog:** products, product pages and photos are cached in SQLite and the image cache.
  Browsing and search work without internet. The cache refreshes every 10 minutes when online.
- **City / warehouse:** price and stock come from the warehouse that serves the chosen city
  (sent as the `X-Warehouse-Code` header).
- **Cart:** guest cart (`X-Cart-Key`) that merges into the user cart on login. Coupons, quantity, ladder discounts.
- **Login:** SMS one-time code (`/api/auth/sms/`, JWT with automatic refresh).
- **Checkout:** address (add / edit), delivery day and time slot, payment gateway, wallet, notes.
  The bank page opens in the browser. Back in the app, the result is checked automatically
  (`/api/checkout/result/<id>/`).
- **Account:** orders with status timeline and "buy again", addresses, wallet and transactions,
  club level and points, profile.
- **Notifications:** order status changes trigger a local notification and appear in the in-app inbox.
- **Games (fully offline, Flame engine):** «برج شکلات» (one-tap chocolate stacking), «شکار خوراکی» (catch),
  «حافظه شونیز» (memory), «ضربه سریع» (tap).
  Each game earns coins stored on the device.

- **Game world (v1.1):** player card (avatar, level/XP, coins, daily streak), daily chest, daily and weekly
  missions, badges, confetti celebrations. All progress is stored on the device (`lib/play/progress.dart`).
- **Leaderboards and challenges:** weekly / all-time boards per game, end-of-game panel with weekly rank,
  "challenge friends" share card (image + text + invite code). Uses the server endpoints `/api/play/*`
  (Django app `play`, branch `parsa/app-play` of the main repo). Without them, the app keeps working
  offline and queues scores until the endpoints exist and the user logs in.
- **Invites:** the user's referral coupon is the invite code (friend gets the first-order discount).
- **Gift mode:** "send as a gift" from the product page or the cart, with a card theme, recipient name and
  message. It is sent to the shop in the order notes (no backend change).

## Project layout

```
lib/core/      config, API client (dio + cookies + JWT), storage (prefs + SQLite), formatting
lib/data/      models matching the API payloads; stores (catalog, cart, auth)
lib/services/  notifications
lib/ui/        theme, widgets, screens
lib/games/     games and local game stats
android/       only the files we customise (manifest, app/build.gradle.kts, MainActivity, notification icon)
```

The rest of the Android project (Gradle wrapper, settings, launcher icons) is generated in CI by
`flutter create` and `flutter_launcher_icons`, pinned to Flutter **3.29.3**.

## Build

### In GitHub Actions (default)

Every push runs `.github/workflows/build.yml`, which runs analysis and builds a release APK.
Download the APK from the run's **Artifacts** (`shonizplus-apk`).

### Locally (needs Flutter 3.29.x + Android SDK, about 5 GB)

```bash
flutter create --platforms=android --org ir.shonizplus --project-name shonizplus_app .
rm -rf android/app/src/main/kotlin/ir/shonizplus/shonizplus_app test/widget_test.dart
flutter pub get
dart run flutter_launcher_icons
flutter run                 # on a device or emulator
flutter build apk --release
```

## Release signing (required before Cafe Bazaar)

Without a keystore, the APK is signed with the debug key. That is fine for testing, but **not for the store.**
Create a permanent upload key once and keep it safe: losing it means you can never update the app on Bazaar.

```bash
keytool -genkey -v -keystore shonizplus-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias shonizplus
base64 -w0 shonizplus-upload.jks   # paste into the KEYSTORE_BASE64 secret
```

Add these GitHub repository secrets: `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`.

## Push notifications

Order status notifications already work without any server change: the app compares order statuses
when it opens, when it resumes, and every 5 minutes while it is open.

**Marketing / broadcast push** (e.g. "new discount") needs a push provider. Options: Pushe or Najva
(Iranian, more reliable in Iran), or Firebase Cloud Messaging. Create an account, then add the provider's
Flutter SDK in `lib/services/notifications.dart`. Use the user's phone number as the provider's custom ID
so the dashboard can target a single customer.

## iOS

`.github/workflows/ios.yml` (manual: Actions → "Build iOS (unsigned IPA)" → Run workflow) builds an
**unsigned** `.ipa` on a macOS runner. An iPhone only installs signed apps, so one of these is needed:

1. An Iranian iOS app store (Sibche, Anardoni, Sibapp...): upload the unsigned IPA; the store signs and
   distributes it (check each store's current terms and price).
2. Apple Developer account (99 USD/year) → TestFlight / App Store; needs a Mac or a CI signing setup
   (certificate + provisioning profile as secrets).
3. Meanwhile: the website (shonizplus.ir) can be added to the iPhone home screen from Safari.

## Cafe Bazaar checklist

- [ ] Release keystore + secrets (above)
- [ ] Bump `version:` in `pubspec.yaml` for every upload (`1.1.0+3`, ...)
- [ ] Screenshots, description and privacy policy URL (`/api/privacy-policy/` content exists on the site)
- [ ] Physical goods are paid through the shop's own gateways. Bazaar in-app billing is only for digital goods.
  Check the current Bazaar policy before submitting.
