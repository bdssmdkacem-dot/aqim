# Aqim pre-release validation gate

This checklist applies to the final signed release candidate. Automated success alone does not authorize publication.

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
- [ ] Verify Hafs and Warsh page rendering on pages 1, 2, 3, a surah transition, a juz/hizb boundary, and a late page
- [ ] Verify opening pages 1–2 are fitted as single printed pages without clipping ornaments or misaligning ayah hit regions
- [ ] Verify SVG fit, ayah tap/long-press mapping, reciter selection, audio, search, and surah navigation
- [ ] Verify first-download behavior, offline reopen, text fallback, corrupt-cache recovery, and retry

## Qada and privacy
- [ ] Verify lifetime balances for all five prayers, editing, undo, and persistence
- [ ] Verify the user can record a missed status without changing the qada balance, or explicitly add it to the matching lifetime balance once; direct qada confirmation from the check-in completes it once
- [ ] Verify the qada screen, missed-prayer card, and notification response cannot double-count the same qada completion
- [ ] Verify notification check-in settings: enabled/disabled, selected delay, current-day and next-day scheduling/cancellation
- [ ] Verify daily target, today's progress, estimated days, pause/resume, editable reminder time, opt-in permission, tap-through to qada, cancellation, and reboot restoration
- [ ] Verify qada reminders are silent, once daily, use inexact scheduling, skip the day after its target is met, and stop when the plan is paused or the outstanding balance reaches zero
- [ ] Verify commercial redistribution rights and attribution for all 76 bundled audio recordings in `docs/AUDIO_RIGHTS_REGISTER.md`; replace or exclude any unlicensed file
- [ ] Verify Quran SVG artwork provenance and KFQC digital-use terms, plus CC BY 4.0 polygon-layer notice
- [ ] Verify the in-app Quran source page displays Tanzil copyright/CC BY 3.0 terms and source link, plus Quranpedia, Quran.ws, and KFQC provenance; confirm the shipped Uthmani text remains verbatim from the pinned corpus commit
- [ ] Confirm the Warsh data version matches the reviewed Quranpedia release and its provenance is recorded
- [ ] Confirm qada records are not transmitted by the qada feature
- [ ] Reconcile the privacy policy and Play Data safety form with actual location, ads, UMP, and network behavior

## Monetization and acquisition
- [ ] Test UMP accept, decline, revoke, and privacy-options flows in EEA/UK/Switzerland test geography
- [ ] Confirm existing AdMob IDs and placements are unchanged and no intrusive ads appear in prayer/Quran flows
- [ ] Review Arabic and English store listing text, localized screenshots, and release notes against the shipped build
- [ ] Capture screenshots from the exact release candidate; no mock or unreleased screens
- [ ] Measure store visitors, install clicks, conversion, retention, and ad revenue after release

## Manual device gate
- [ ] Install the final APK on a real Android 13 device
- [ ] Verify notifications, alarm sound, battery restrictions, app restart, offline behavior, narrow-screen layout, and audio playback
- [ ] Confirm no crash, ANR, duplicate Adhan, or data loss during the test cycle

No PR is merged and no production rollout is started until these gates are reviewed and explicitly approved.
