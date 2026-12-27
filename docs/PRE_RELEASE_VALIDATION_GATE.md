# Aqim pre-release validation gate

This checklist applies to the final signed release candidate. Automated success alone does not authorize publication.

**Current candidate version:** `1.0.25+30` (versionCode `30`). Confirm in Play Console that no prior artifact on any testing or production track has consumed versionCode 30 before uploading the final AAB. This is a release-candidate version only; it does not mean the app is ready to publish.

## Automated checks
- [x] Dart formatting verification
- [x] Flutter analyze
- [x] Full Flutter test suite, including qada lifetime-balance and daily-plan tests
- [x] Quran SVG parser and asset-integrity checks
- [x] Android release AAB build
- [x] AAB signing certificate matches the established release certificate
- [x] Android release APK build
- [x] Release artifacts are downloadable and their sizes recorded
- [x] Confirm R8 mapping is present in the release AAB
- [ ] Review Play Console DEX-obfuscation/Vitals after rollout

## Prayer and Adhan
- [ ] Compare prayer times in Morocco and a non-Morocco timezone, online and offline
- [ ] Verify local-date rollover, DST/timezone changes, and estimated-time labeling
- [ ] Verify Adhan refresh, independent today/tomorrow alarm sets, next-day offline scheduling, reboot restoration, connectivity loss, timezone changes, and no duplicate playback
- [ ] Verify an incomplete or malformed AlAdhan response never replaces a complete stored alarm schedule

## Quran
- [ ] Capture and review Hafs and Warsh page screenshots on pages 1, 2, 3, a surah transition, a juz/hizb boundary, and a late page; compare each to the canonical KFQC source artwork
- [ ] Verify opening pages 1–2 are fitted as single printed pages without clipping ornaments or misaligning ayah hit regions; tap the first, middle, and last ayah regions and confirm the correct surah/ayah
- [ ] Verify SVG fit, ayah tap/long-press mapping, reciter selection, audio, search, and surah navigation
- [ ] Verify first-download behavior, offline reopen, text fallback, corrupt-cache recovery, and retry
- [ ] Verify automated Mushaf cache recovery tests: malformed SVG/metadata, riwaya-separated cache paths, concurrent same-page request coalescing, failed-write cleanup, and offline fallback.

## Qada and privacy
- [ ] Verify lifetime balances for all five prayers, editing, undo, and persistence
- [ ] Verify the user can record a missed status without changing the qada balance, or explicitly add it to the matching lifetime balance once; direct qada confirmation from the check-in completes it once
- [ ] Verify the qada screen, missed-prayer card, and notification response cannot double-count the same qada completion
- [ ] Verify notification check-in settings: enabled/disabled, selected delay, current-day and next-day scheduling/cancellation
- [ ] Verify daily target, today's progress, estimated days, pause/resume, editable reminder time, opt-in permission, tap-through to qada, cancellation, and reboot restoration
- [ ] Verify qada reminders are silent, once daily, use inexact scheduling, skip the day after its target is met, and stop when the plan is paused or the outstanding balance reaches zero
- [ ] Verify commercial redistribution rights and attribution for all 84 bundled MP3 recordings in `docs/AUDIO_RIGHTS_REGISTER.md`; replace or exclude any unlicensed file
- [ ] Verify Quran SVG artwork provenance and KFQC digital-use terms, plus CC BY 4.0 polygon-layer notice
- [ ] Verify the in-app Quran source page displays Tanzil copyright/CC BY 3.0 terms and source link, plus Quranpedia, Quran.ws, and KFQC provenance; confirm the shipped Uthmani text remains verbatim from the pinned corpus commit
- [ ] Confirm the Warsh data version matches the reviewed Quranpedia release and its provenance is recorded
- [ ] Confirm qada records are not transmitted by the qada feature
- [ ] Reconcile the privacy policy and Play Data safety form with actual location, ads, UMP, and network behavior
- [ ] Run privacy disclosure contract tests for AlAdhan, Nominatim, Overpass, and saved-coordinate behavior after permission revocation in Arabic, English, and French.

## Monetization and acquisition

- [ ] Verify the committed `google_mobile_ads 9.3.0` and Kotlin Gradle Plugin `2.3.21` lock/configuration in the final exact-head AAB; confirm Android Google Mobile Ads SDK `25.5.0`, UMP `4.0.0`, and unchanged AdMob application ID, ad-unit IDs, placements, and request frequency.
- [ ] Test UMP accept, decline, revoke, and privacy-options flows in EEA/UK/Switzerland test geography
- [ ] Confirm existing AdMob IDs and placements are unchanged and no intrusive ads appear in prayer/Quran flows
- [ ] Review Arabic and English store listing text, localized screenshots, and release notes against the shipped build
- [ ] Capture screenshots from the exact release candidate; no mock or unreleased screens
- [ ] Measure store visitors, install clicks, conversion, retention, and ad revenue after release

## Manual device gate
- [ ] Install the exact APK from the successful CI artifact on a real Android 13 device; record the artifact SHA-256 and installed build version
- [ ] Verify notifications, alarm sound, battery restrictions, app restart, offline behavior, narrow-screen layout, and audio playback
- [ ] Capture evidence: app/build version, Android version, timezone, notification permission state, and screenshots of the Quran page matrix; confirm no crash, ANR, duplicate Adhan, or data loss during the test cycle

Code may be merged into `main` only after the consolidated integration branch passes its exact-head CI, code review, dependency-lock verification, and pre-merge checks. Physical-device acceptance is intentionally deferred until after the approved code is merged into `main`, but remains mandatory before any production rollout. No production rollout is started until all legal, privacy, device, and Play Console gates are explicitly approved.


## Historical CI artifact — not the current release candidate

The successful artifact from commit `f32221160afade4bf25a066c074315e484c7252e` and workflow [50897078517](https://github.com/bdssmdkacem-dot/aqim/actions/runs/50897078517) is retained for traceability only. Later app/test and policy commits changed the branch head, so this APK must not be used as final-release evidence.

## Consolidated pre-merge regression coverage

- [ ] Confirm onboarding completion persists before the root gate changes, and retry remains available if persistence fails.
- [ ] Confirm startup location reads never request location permission and prayer-time refresh never requests notification permission.
- [ ] Confirm explicit notification permission grant triggers prayer-alert rescheduling.
- [ ] Confirm no mock prayer times or false next-prayer label appear when no valid location/times are available.
- [ ] Confirm first-frame rendering does not await Mobile Ads SDK; UMP refresh begins after first frame; banner/interstitial requests await both SDK readiness and UMP consent.

## Consolidated commercial-readiness integration — 2026-12-27

- PR #27 (Hafs/Warsh Mushaf base) was merged into `main` on 2026-12-22 at merge commit `78a5f9bf4324bef719d731538e411489b7db2c17`.
- Focused development branches #28–#31 passed their own exact-head PR CI, but #28 conflicts with the newer `main` history and must not be force-merged.
- A fresh integration branch `integration/commercial-readiness-dec-2026` was created from the latest `main`. It consolidates onboarding persistence and permission-prompt fixes, Google Mobile Ads 9.3.0/Kotlin 2.3.21 dependency lock, non-blocking Mobile Ads/UMP startup, location-service privacy disclosures, and Mushaf cache resilience tests.
- The consolidated branch must pass a new full PR CI run on its own exact head. Individual branch successes are not evidence that the combined tree builds.
- The PR #29 push workflow encountered a Maven Central HTTP 429 on its AAB build; its pull-request workflow passed. This transient push failure is not counted as a successful release artifact.
- The real-device test matrix remains deferred until after merge, as requested, and is required before production.

## Remaining release blockers

- Prayer/Adhan scheduling and duplicate-playback acceptance across online/offline, date/timezone changes, next-day scheduling, and reboot.
- Real Hafs/Warsh printed-page screenshot comparison and tap-region acceptance.
- Lifetime qada workflow and reminder acceptance on Android.
- Verification of commercial redistribution rights for all 84 MP3 files and Quran data/artwork licenses.
- EEA/UK/Switzerland UMP accept/decline/revoke/privacy-options behavior and final Play Data Safety reconciliation.
- Final exact-head signed AAB/APK, artifact hashes, release-certificate check, and Play Console version-code confirmation.
- After merge: physical-device acceptance on Android 13, including onboarding with denied optional permissions, notifications, alarm audio, offline startup, force-stop/reboot, Quran pages, qada, and data retention.

`1.0.25+30` remains a candidate version only. It is not approved for production.
