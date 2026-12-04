# Shoniz Plus: Android app

Native Flutter app for [shonizplus.ir](https://shonizplus.ir). It talks to the existing Django REST API
(`/api/`, documented at `/api/docs/`). **No backend changes are needed.**

## Features (v1.0.0)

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

## Cafe Bazaar checklist

- [ ] Release keystore + secrets (above)
- [ ] Bump `version:` in `pubspec.yaml` for every upload (`1.0.1+2`, ...)
- [ ] Screenshots, description and privacy policy URL (`/api/privacy-policy/` content exists on the site)
- [ ] Physical goods are paid through the shop's own gateways. Bazaar in-app billing is only for digital goods.
  Check the current Bazaar policy before submitting.
