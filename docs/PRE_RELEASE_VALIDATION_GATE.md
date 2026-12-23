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

## Monetization and acquisition

- [ ] Upgrade `google_mobile_ads` from the committed 5.3.1 plugin line (deprecated by Google on 2026-02-17; currently listed sunset window Q2 2027) to a supported release; preserve the existing AdMob application ID, ad-unit IDs, placements, and frequency, then re-verify the exact transitive SDK versions in the final AAB.
- [ ] Test UMP accept, decline, revoke, and privacy-options flows in EEA/UK/Switzerland test geography
- [ ] Confirm existing AdMob IDs and placements are unchanged and no intrusive ads appear in prayer/Quran flows
- [ ] Review Arabic and English store listing text, localized screenshots, and release notes against the shipped build
- [ ] Capture screenshots from the exact release candidate; no mock or unreleased screens
- [ ] Measure store visitors, install clicks, conversion, retention, and ad revenue after release

## Manual device gate
- [ ] Install the exact APK from the successful CI artifact on a real Android 13 device; record the artifact SHA-256 and installed build version
- [ ] Verify notifications, alarm sound, battery restrictions, app restart, offline behavior, narrow-screen layout, and audio playback
- [ ] Capture evidence: app/build version, Android version, timezone, notification permission state, and screenshots of the Quran page matrix; confirm no crash, ANR, duplicate Adhan, or data loss during the test cycle

No production rollout is started until all pre-release gates, including the deferred physical-device gate, are reviewed and explicitly approved. Merge into `main` may occur after all pre-merge gates are complete; physical-device acceptance remains mandatory after merge and before production rollout.


## Historical CI artifact — not the current release candidate

The successful artifact from commit `f32221160afade4bf25a066c074315e484c7252e` and workflow [50897078517](https://github.com/bdssmdkacem-dot/aqim/actions/runs/50897078517) is retained for traceability only. Later app/test and policy commits changed the branch head, so this APK must not be used as final-release evidence.

## Current candidate tracking — 2026-12-22

- PR: [#27](https://github.com/bdssmdkacem-dot/aqim/pull/27) (draft; not merged).
- Exact head at this document revision: `791a637e4e3ca1f7be5e205af251e97b64afdc8f`.
- Workflow: [51156411439](https://github.com/bdssmdkacem-dot/aqim/actions/runs/51156411439) (queued when recorded).
- Do not begin final device acceptance using an artifact from an earlier commit. Download and record the APK/AAB only after this exact-head workflow succeeds; if the branch moves, use the new head's successful run.


## Onboarding completion regression gate — 2026-12-23

- [ ] Fresh install: complete onboarding with every optional permission denied; reach MainShell without waiting for location, network, notification scheduling, exact alarms, DND, or battery settings.
- [ ] Fresh install: grant each permission individually and verify the user can continue without granting the others.
- [ ] Disable internet and location services before first launch; verify onboarding still completes and the home screen remains usable with a clear unavailable-times state.
- [ ] Reopen after force-stop and reboot; verify `ob_complete` persists and the app does not return to onboarding.
- [ ] Verify local prayer history, qada balances, and preferences remain intact across permission changes and offline startup.
- [ ] Verify failed battery-prompt bookkeeping cannot delay navigation; its persistence failure is logged and non-fatal.
- [ ] Run the full Flutter test suite, analyzer, signed AAB/APK builds, and certificate checks on the exact current PR head.
- [ ] Install the exact current-head APK on a physical Android device and retain screenshots/logcat evidence. (Deferred until after merge; mandatory before production rollout.)

## Merge sequencing decision — 2026-12-23

Physical-device testing is intentionally deferred until all remaining code, automated validation, release-artifact, signing, documentation, and policy-review stages are complete and the approved changes have been merged into `main`. This deferral does not waive the device test: it remains a mandatory post-merge release-acceptance gate before any production rollout. The pre-merge gate requires successful CI on the exact final PR head, passing automated tests/analyzer, verified AAB/APK build outputs and signing certificate, and completed code/policy review. Do not claim device validation before it is performed.

The onboarding regression fix may be merged only after all pre-merge gates above are complete; physical-device acceptance is performed against the exact merged `main` release candidate and before production rollout.
