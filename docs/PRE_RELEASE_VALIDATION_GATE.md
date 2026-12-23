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
- [ ] Run privacy disclosure contract tests ensuring AlAdhan, Nominatim, Overpass, saved-coordinate retention, and behavior after location-permission revocation are accurately described in Arabic, English, and French.

## Monetization and acquisition

- [ ] Upgrade `google_mobile_ads` from 5.3.1 to supported 9.3.0 and Android Kotlin Gradle Plugin from 2.1.0 to 2.3.21 (required by GMA Android SDK 25.5.0 Kotlin metadata); commit the exact reviewed `pubspec.lock` resolution and verify the Android/iOS GMA plus UMP versions in the final AAB. Preserve the AdMob application ID, ad-unit IDs, existing placements, and request frequency.
- [ ] Test UMP accept, decline, revoke, and privacy-options flows in EEA/UK/Switzerland test geography
- [ ] Confirm existing AdMob IDs and placements are unchanged and no intrusive ads appear in prayer/Quran flows
- [ ] Review Arabic and English store listing text, localized screenshots, and release notes against the shipped build
- [ ] Capture screenshots from the exact release candidate; no mock or unreleased screens
- [ ] Measure store visitors, install clicks, conversion, retention, and ad revenue after release

## Manual device gate
- [ ] Install the exact APK from the successful CI artifact on a real Android 13 device; record the artifact SHA-256 and installed build version
- [ ] Verify notifications, alarm sound, battery restrictions, app restart, offline behavior, narrow-screen layout, and audio playback
- [ ] Capture evidence: app/build version, Android version, timezone, notification permission state, and screenshots of the Quran page matrix; confirm no crash, ANR, duplicate Adhan, or data loss during the test cycle

Integration into `main` may proceed after all pre-merge code, automated-test, artifact, signing, licensing, privacy, and SDK-review gates are complete. The physical-device acceptance gate is intentionally performed after merge against the exact merged build and remains mandatory before production rollout.


## Historical CI artifact — not the current release candidate

The successful artifact from commit `f32221160afade4bf25a066c074315e484c7252e` and workflow [50897078517](https://github.com/bdssmdkacem-dot/aqim/actions/runs/50897078517) is retained for traceability only. Later app/test and policy commits changed the branch head, so this APK must not be used as final-release evidence.

## Current candidate tracking — 2026-12-22

- PR: [#27](https://github.com/bdssmdkacem-dot/aqim/pull/27) (draft; not merged).
- Exact head at this document revision: `791a637e4e3ca1f7be5e205af251e97b64afdc8f`.
- Workflow: [51156411439](https://github.com/bdssmdkacem-dot/aqim/actions/runs/51156411439) (queued when recorded).
- Do not begin final device acceptance using an artifact from an earlier commit. Download and record the APK/AAB only after this exact-head workflow succeeds; if the branch moves, use the new head's successful run.


## Onboarding and startup regression acceptance — 2026-12-23

- [ ] Complete first-run onboarding when location, notification, exact-alarm, DND, full-screen, and battery-optimization permissions are individually denied or left unavailable; no optional permission or network operation may block entry to MainShell.
- [ ] Verify startup location refresh checks existing permission only and never opens a system permission prompt; only the explicit onboarding/settings action may request location permission.
- [ ] Verify onboarding completion is persisted before in-memory state changes, and remains complete after app recreation/force-stop.
- [ ] Verify failure to persist onboarding completion keeps the retry path available and does not falsely mark onboarding complete.
- [ ] Verify offline first launch with GPS disabled and no prior saved location remains usable, clearly reports unavailable prayer times, and allows permission setup later.
- [ ] Verify local prayer history, qada balances, and preferences remain intact after onboarding completion and denied permissions.

## Merge sequencing — 2026-12-23

PR #27 was merged into `main` on 2026-12-22 (merge commit `78a5f9bf4324bef719d731538e411489b7db2c17`) to integrate the commercial hardening and Hafs/Warsh reader for subsequent acceptance. This was not production approval. PR #28 carries the onboarding completion/startup fixes; this branch carries the supported Google Mobile Ads dependency update. Do not treat CI from a previous commit as evidence for a later head. Physical-device testing is deferred until all remaining code and pre-merge release gates are complete and merged into `main`; it must then pass before production rollout.


## Verified Google Mobile Ads 9.3 release build — 2026-12-23

PR #29 exact head `897cca1db103686f964ec0c2a4044b64ad720b3a` passed pull-request workflow [#1405](https://github.com/bdssmdkacem-dot/aqim/actions/runs/51398055201): format, analyzer, full Flutter tests, lock resolution check, signed AAB, established signing certificate check, APK, and artifact upload.

Artifact `aqim-release` ID `17691027895`, SHA-256 `48ad07d41e3e9972239abc3b2023f19c5442066618b49bd0c99502b368be6291`.
- Generated lock resolves `google_mobile_ads 9.3.0`.
- Final AAB contains Android Google Mobile Ads SDK `25.5.0` and UMP SDK `4.0.0`.
- AAB size: 120,301,423 bytes. APK size: 141,852,038 bytes.
- AAB signing SHA-1: `2E:49:21:FC:3C:99:26:48:17:AE:D7:26:DC:CC:B5:4C:51:2B:E7:D8`, matching the established release certificate.
- Android manifest still contains AdMob application ID `ca-app-pub-1377346158677931~6762437167`.

The artifact includes the generated `pubspec.lock`, but the repository lockfile is still the pre-upgrade 5.3.1 version on this branch. **Do not merge PR #29 until the exact reviewed generated lockfile is committed to the branch and CI passes on that final commit.** The plugin/AAB check above is build evidence for this head only; it is not a substitute for a committed dependency lock.
