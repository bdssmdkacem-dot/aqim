# Aqim Play Data safety reconciliation — evidence worksheet

**Status: review required before production.** This document maps observable app behavior to the Play Console Data safety review. It is not a completed legal declaration. The final answers must be checked against the exact release artifact, the current Google Mobile Ads SDK disclosures, and the Play Console SDK/data collection guidance.

## 1. App-owned local records

The app stores the following in Android app preferences or app-private storage:

- Saved prayer location and prayer/notification preferences. The last known latitude/longitude are retained locally and may continue to be used for AlAdhan prayer-time requests, Nominatim reverse geocoding, and Overpass nearby-mosque requests after location permission is revoked, until app data is cleared or Aqim is uninstalled.
- Daily prayer status, missed-prayer tally, and an optional reason selected by the user.
- Qada balance by prayer, qada completion events, daily target, and reminder settings.
- Quran reading position/riwaya, adhkar progress, and other habit preferences.
- In-app notification inbox entries.

The qada tracker and prayer-status implementation do not make a network request to an Aqim backend. Aqim has no account system. These local records are not intentionally sent to Aqim servers or AdMob by the qada feature.

Android Auto Backup is enabled for the app's Flutter SharedPreferences file only. The Android system may include that file in a device backup if the user has enabled backup. The exact backup behavior and restoration should be tested on supported Android versions and reflected in the privacy policy.

## 2. Network destinations visible in app code

Before release, verify the current implementation and actual network traffic for each destination:

- AlAdhan API: prayer-time calculation requests use the saved coordinates and selected calculation method.
- OpenStreetMap Nominatim: reverse geocoding to resolve a city/area name from coordinates.
- OpenStreetMap Overpass: nearby mosque searches using location coordinates.
- Google Mobile Ads / AdMob: advertising requests; the Android manifest declares the Google Ads application ID and AD_ID permission.
- Google UMP: consent information and privacy-options flow used before requesting ads where applicable.
- Quran content sources: pinned Quran text is prepared during CI; Quran.ws SVG pages are fetched on demand and cached locally. Confirm the runtime URLs and requests from the release build.
- MP3Quran.net: when the recitation player is used, the app requests reciter/timing metadata from `mp3quran.net` and streams audio from `server*.mp3quran.net`. These requests disclose ordinary connection metadata such as IP address. Confirm all active hosts and requests against the exact release build; review the provider's terms and recording-level rights separately.

Do not describe local-only qada records as transmitted to these services unless an actual code path or network capture proves that.

## 3. Android permissions and behaviors to reconcile

The release manifest declares Internet, fine/coarse location, exact alarms, full-screen intent, notifications, boot completed, battery-optimization exemption request, notification-policy access, wake lock, foreground media playback, and advertising ID permissions.

For each permission, document the user-facing feature and test the actual runtime request. In particular:
- Location permission must remain optional, with a clear fallback or explanation. Revocation prevents new device-location reads but does not automatically erase the last saved coordinates; disclose this clearly and verify it against the final runtime behavior.
- POST_NOTIFICATIONS denial must not crash the app or falsely claim reminders are active.
- Exact-alarm and full-screen-intent access must be requested only for the existing alarm behavior that needs them; optional qada habit reminders use inexact scheduling.
- The battery optimization prompt must remain optional and explain why it is shown.



## 4. Google Mobile Ads / UMP package inventory

The current release candidate upgrades the Flutter plugin from `google_mobile_ads 5.3.1` to `9.3.0`. The release CI resolves and retains `pubspec.lock`; use that exact file and inspect the final signed AAB before completing Play Console declarations.

The official 9.3.0 changelog records these platform SDK dependencies:
- Android Google Mobile Ads SDK: `25.5.0`.
- Android Google Mobile Ads Next-Gen SDK: `1.7.0`.
- Android UMP SDK: `4.0.0`.
- iOS Google Mobile Ads SDK: `13.13.0`.
- iOS UMP SDK: `3.1.0`.

The Android dependency upgrade also requires a compatible Kotlin compiler. The 25.5.0 Android Ads artifact contains Kotlin metadata `2.3.0`; the previous project Kotlin Gradle Plugin `2.1.0` failed during `:app:compileReleaseKotlin`. The candidate updates `org.jetbrains.kotlin.android` to `2.3.21`, which is compatible with the repository's existing Gradle `8.11.1` and Android Gradle Plugin `8.9.1` according to the Kotlin compatibility table. Preserve the existing Android Gradle Plugin and Gradle wrapper unless the exact-head CI demonstrates a further compatibility requirement.

Google's current Flutter SDK lifecycle table marks plugin versions 5.0.0–5.3.1 as deprecated (deprecation date: 2026-02-17; current listed sunset window: Q2 2027). The 9.x line is supported. This upgrade is a release-maintenance requirement, not authorization to change advertising placement or frequency.

The Google Mobile Ads disclosure identifies data practices that must be mapped to Play Console's data types and purposes for the exact SDK, including IP address, app interactions, diagnostics, and device/account identifiers. Confirm the current disclosure against the exact version and enabled features; do not copy this checklist blindly. The privacy policy must describe the same observable practices.

Official references:
- Google Flutter plugin lifecycle: https://developers.google.com/ad-manager/mobile-ads-sdk/flutter/deprecation
- Google Mobile Ads plugin changelog: https://github.com/googleads/googleads-mobile-flutter/blob/main/packages/google_mobile_ads/CHANGELOG.md
- Google Play data disclosure for Mobile Ads SDK: https://developers.google.com/admob/android/privacy/play-data-disclosure
- UMP Flutter setup and test geography: https://developers.google.com/admob/flutter/privacy
- Kotlin/Gradle/AGP compatibility: https://kotlinlang.org/docs/gradle-configure-project.html

## 5. Quran page CDN disclosure

The runtime Mushaf reader requests SVG page artwork and ayah-region JSON from the versioned Quran.ws CDN on demand. These requests disclose ordinary connection metadata to that service (including the request IP address); downloaded page assets are cached in app-private storage. The bundled Quran text remains the offline fallback. Include this service in the final third-party inventory and privacy notice; verify the final runtime URL from the release APK/AAB.

## 6. SDK and advertising verification required

The Flutter dependency list includes `google_mobile_ads`; the manifest includes `com.google.android.gms.permission.AD_ID`. Do not infer the complete SDK data collection list from the manifest alone.

Before completing Play Console Data safety:
1. Inspect the exact release AAB's dependency/SDK inventory.
2. Review Google's current Mobile Ads SDK data disclosure and the privacy terms of any other runtime SDK.
3. Verify UMP behavior in EEA/UK/Switzerland test geography: consent required, accept, decline, privacy-options entry point, and revoke/change.
4. Compare the answers in Play Console with the exact SDK versions and current app behavior.
5. Recheck after any SDK upgrade or manifest change.

## 7. Evidence to retain

- Release commit SHA and AAB SHA-256.
- Manifest and dependency inventory from that exact build.
- Redacted network capture for location, prayer-time, Quran-page, and ad requests.
- UMP test screenshots/logs for each required state.
- Android Auto Backup/restore test result.
- Final privacy-policy URL and Play Console Data safety review date.

## 8. Release decision

Do not mark this worksheet complete based only on source inspection. A release owner must reconcile it with the exact signed AAB, actual network behavior, Google SDK disclosures, and the submitted Play Console form.


## Quranpedia Warsh dataset release pin — 2026-12-27

The official Quranpedia dump manifest currently reports version `2026-12-27`, generated at `2026-12-27T03:32:04+00:00`. Its matching official data license is also version `2026-12-27`. The release preparation script now requires both the manifest and the downloaded mushaf-4 dump license metadata to match this reviewed version before generating the compact Warsh asset. It also validates the 114 surahs and complete 604-page map.

The official license permits use inside apps without attribution; it recommends a visible source link. Republishing the dataset itself as a downloadable database requires attribution and the version. The app continues to include Quranpedia provenance and a source link. This does not establish rights for unrelated third-party fields or other bundled audio; those remain separately gated.

Official sources:
- Manifest: https://api.quranpedia.net/dumps/manifest.json
- Data license: https://quranpedia.net/dumps/LICENSE.md
- Dump source: https://api.quranpedia.net/dumps/mushafs-4.json.gz
