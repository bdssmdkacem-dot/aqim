# Aqim Play Data safety reconciliation — evidence worksheet

**Status: review required before production.** This document maps observable app behavior to the Play Console Data safety review. It is not a completed legal declaration. The final answers must be checked against the exact release artifact, the current Google Mobile Ads SDK disclosures, and the Play Console SDK/data collection guidance.

## 1. App-owned local records

The app stores the following in Android app preferences or app-private storage:

- Saved prayer location and prayer/notification preferences.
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

Do not describe local-only qada records as transmitted to these services unless an actual code path or network capture proves that.

## 3. Android permissions and behaviors to reconcile

The release manifest declares Internet, fine/coarse location, exact alarms, full-screen intent, notifications, boot completed, battery-optimization exemption request, notification-policy access, wake lock, foreground media playback, and advertising ID permissions.

For each permission, document the user-facing feature and test the actual runtime request. In particular:
- Location permission must remain optional, with a clear fallback or explanation.
- POST_NOTIFICATIONS denial must not crash the app or falsely claim reminders are active.
- Exact-alarm and full-screen-intent access must be requested only for the existing alarm behavior that needs them; optional qada habit reminders use inexact scheduling.
- The battery optimization prompt must remain optional and explain why it is shown.



## 4A. Resolved Google Mobile Ads / UMP package inventory

The committed lockfile currently resolves the Flutter plugin to `google_mobile_ads 5.3.1`. The official Google Flutter plugin changelog records that the 5.3.0 line uses Android Google Mobile Ads SDK 23.6.0 and Android UMP SDK 3.1.0; 5.3.1 is a patch release after that dependency update. Confirm the exact transitive versions again from the final AAB before completing the declaration.

Google's current Flutter SDK lifecycle table marks plugin versions 5.0.0–5.3.1 as **deprecated** (deprecation date: 2026-02-17; current listed sunset window: Q2 2027). They may still serve ads while deprecated, but technical support is no longer available. This is a release-maintenance blocker: upgrade to a currently supported plugin line, then re-run the full release build, signature verification, UMP tests, and ad-placement regression checks. Preserve the existing AdMob application ID, ad-unit IDs, placements, and frequency; do not treat this as authorization to add or move ads.

Official references:
- Google Flutter plugin lifecycle: https://developers.google.com/ad-manager/mobile-ads-sdk/flutter/deprecation
- Google Mobile Ads plugin changelog: https://github.com/googleads/googleads-mobile-flutter/blob/main/packages/google_mobile_ads/CHANGELOG.md
- Google Play data disclosure for Mobile Ads SDK: https://developers.google.com/admob/android/privacy/play-data-disclosure
- UMP Flutter setup and test geography: https://developers.google.com/admob/flutter/privacy

The current Google Mobile Ads disclosure describes automatic collection/sharing by the latest legacy SDK of IP address, user product interactions, diagnostic information, and device/account identifiers. Map these to the applicable Play Console data types and purposes for the exact SDK version and enabled features; do not copy the checklist blindly. The privacy policy must describe the same observable practices.

## 4B. Quran page CDN disclosure

The runtime Mushaf reader requests SVG page artwork and ayah-region JSON from the versioned Quran.ws CDN on demand. These requests disclose ordinary connection metadata to that service (including the request IP address); downloaded page assets are cached in app-private storage. The bundled Quran text remains the offline fallback. Include this service in the final third-party inventory and privacy notice; verify the final runtime URL from the release APK/AAB.

## 4. SDK and advertising verification required

The Flutter dependency list includes `google_mobile_ads`; the manifest includes `com.google.android.gms.permission.AD_ID`. Do not infer the complete SDK data collection list from the manifest alone.

Before completing Play Console Data safety:
1. Inspect the exact release AAB's dependency/SDK inventory.
2. Review Google's current Mobile Ads SDK data disclosure and the privacy terms of any other runtime SDK.
3. Verify UMP behavior in EEA/UK/Switzerland test geography: consent required, accept, decline, privacy-options entry point, and revoke/change.
4. Compare the answers in Play Console with the exact SDK versions and current app behavior.
5. Recheck after any SDK upgrade or manifest change.

## 5. Evidence to retain

- Release commit SHA and AAB SHA-256.
- Manifest and dependency inventory from that exact build.
- Redacted network capture for location, prayer-time, Quran-page, and ad requests.
- UMP test screenshots/logs for each required state.
- Android Auto Backup/restore test result.
- Final privacy-policy URL and Play Console Data safety review date.

## 6. Release decision

Do not mark this worksheet complete based only on source inspection. A release owner must reconcile it with the exact signed AAB, actual network behavior, Google SDK disclosures, and the submitted Play Console form.
