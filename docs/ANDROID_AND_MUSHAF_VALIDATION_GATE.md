# Android device and Mushaf visual validation gate

Status: **not yet executed on a physical device**.
Scope: the Hafs/Warsh Mushaf base merged through PR #27 and the consolidated release candidate in PR #38. This checklist is an evidence gate, not a declaration that the app has passed.

## Exact candidate

- Base PR: [#27](https://github.com/bdssmdkacem-dot/aqim/pull/27), merged on 2026-12-22 at `78a5f9bf4324bef719d731538e411489b7db2c17`.
- Current consolidated candidate PR: [#38](https://github.com/bdssmdkacem-dot/aqim/pull/38).
- Do not use the historical PR #27 artifact as evidence for the current candidate. Install/test only the exact signed APK from the successful final-head CI run for PR #38 after merge.

## 1. Physical Android test matrix

Record device model, Android version, Aqim version/build, date, timezone, battery mode, and notification permission state. Run on the user's Android 13 phone first; add at least one current Android 14/15 device before production.

| ID | Scenario | Procedure | Pass condition / evidence |
|---|---|---|---|
| A01 | Fresh install and permissions | Install cleanly; open Aqim; grant notifications and location only when requested. | App opens; no crash; permission prompts match the feature being enabled. |
| A02 | Schedule prayer alerts | Enable Adhan; verify all five prayer times and selected sounds for the saved Morocco location. | One intended alert per prayer; correct sound/title; no duplicate playback. |
| A03 | App process closed | Schedule next prayer, swipe Aqim away, lock screen. | Native Adhan still starts once at the scheduled time. |
| A04 | Screen off / idle | Repeat with screen off and device idle. | Alert is delivered; record any OEM battery restriction or delay. |
| A05 | Network loss after schedule | Schedule while online, then disable Wi-Fi and mobile data before the next prayer. | Stored alarm still fires once; no one-hour-later duplicate. |
| A06 | Reboot | Schedule next prayer, reboot before it, unlock, wait for receiver restoration. | Remaining schedule is restored; no duplicate or missing prayer. |
| A07 | Timezone change | With future alarms stored, change timezone and then restore it. | Stale alarms are replaced; each prayer fires at the recalculated local time. |
| A08 | Manual clock change | Move device clock forward/back, then restore automatic time. | No stale duplicate; next schedule recovers. |
| A09 | Sound stop action | Start an Adhan test and use the notification's stop action. | Audio stops, foreground notification disappears, service releases playback resources. |
| A10 | Adhan disabled | Disable Adhan after scheduling. | Previously stored native alerts do not start audio. |
| A11 | Pre-prayer reminder | Enable one pre-prayer sound and test with app closed. | Correct pre-prayer sound fires once; it is not confused with full Adhan playback. |
| A12 | Qada reminder permission revoked | Enable daily qada reminder, revoke notification permission in Android settings, then resync in Aqim. | Screen displays the scheduling failure; balance edits and qada completion still work. |
| A13 | Qada reminder disabled | Disable reminder and complete the remaining balance. | Daily qada reminder is cancelled and does not return unexpectedly. |
| A14 | Repeated day boundary | Keep the device through local midnight with Adhan enabled. | Today and tomorrow schedules remain distinct; no cross-day duplicate. |

For exact-alarm access, Android notification permission, and battery optimization, record the actual system settings shown on the device. Do not instruct users to disable all battery protections globally; document OEM-specific exceptions only when observed.

## 2. Hafs and Warsh visual comparison

The active text-reader path uses `TextQuranScreen` + `MushafPageArtwork`. The page SVG and ayah hit-region JSON are fetched from the versioned Quran.ws CDN and cached locally; the Arabic verse text is bundled offline. First-time page artwork therefore requires a network connection, while downloaded pages should remain readable offline.

Validate both riwayas independently. For each screenshot, record riwaya, page number, device resolution, font/display scaling, app commit, and whether the page was already cached.

| Sample | Why it is selected | Hafs | Warsh |
|---|---|---|---|
| 1 | Opening page; special viewBox fitting | pending | pending |
| 2 | Al-Baqara opening; special viewBox fitting | pending | pending |
| 3 | First standard page after opening spread | pending | pending |
| 9 | Early multi-line page | pending | pending |
| 187 | At-Tawbah start; no basmala heading treatment | pending | pending |
| 262 | Mid-mushaf page | pending | pending |
| 604 | Final page and bottom ornaments/page number | pending | pending |

For each of the 14 page/riwaya combinations:

1. Compare against the matching official printed edition, not a different riwaya or a generic Quran text.
2. Check the entire printed page: surah heading, basmala where applicable, ayah glyphs/diacritics, line breaks, margins, ornaments, frame, and page number.
3. Confirm no cropping, stretching, clipping, blank areas, or unexpected scroll behavior. The intended reader is page-by-page RTL.
4. Tap several ayah lines at the top, middle, and bottom; confirm the selected surah/ayah and tafsir/audio actions correspond to the tapped region.
5. Close the app, reopen it, and confirm the riwaya-specific last page is restored.
6. After the artwork is cached, enable airplane mode and reopen the same pages. The printed artwork must still display. On an uncached page, the app must show the text fallback clearly rather than a broken/blank page.
7. Switch Hafs ↔ Warsh and confirm the page position is stored independently for each riwaya.

**Visual acceptance:** no page is approved from a single screenshot of page 1. The sampled pages above are the minimum gate; after they pass, perform a full 604-page automated availability/render sweep for both editions and investigate every missing or malformed page. Visual sample review does not certify Qur'anic text accuracy by itself; compare against the authoritative edition and have the edition/source metadata reviewed.

## 3. Evidence package

Attach to the PR:
- Screenshots for all 14 sampled page/riwaya combinations (full screen, not cropped to the text block).
- Short screen recordings for RTL page turns, riwaya switching, ayah hit-testing, and cached airplane-mode reading.
- A test log for A01–A14 with pass/fail/not-run, device/build details, and observations.
- For every failure: exact page/prayer, reproduction steps, screenshot/video, and relevant Android logcat excerpt with personal location data removed.

Do not mark a test as passed from source inspection or Flutter unit tests. Source-level contract tests are useful regression guards but do not exercise Android AlarmManager delivery, OEM power management, real audio playback, or visual rendering on a phone.

## 4. Release gate

PR #27 is merged, but its device and visual acceptance remains open. The current consolidated code candidate must pass the following before production:
- CI is green on the exact candidate head.
- A01–A14 have real-device evidence, with any OEM-specific limitations documented.
- Hafs and Warsh visual samples pass, including offline cache behavior and ayah hit-testing.
- All failures are fixed and the complete CI run is green again on the resulting head.
- Separate legal/privacy/audio-rights gates are closed (see `AUDIO_RIGHTS_REGISTER.md` and `PLAY_DATA_SAFETY_RECONCILIATION.md`).

## Technical references

- Android exact alarms: https://developer.android.com/develop/background-work/services/alarms
- Android notification runtime permission: https://developer.android.com/develop/ui/views/notifications/notification-permission
- Android boot receiver and background work guidance: https://developer.android.com/develop/background-work
- Flutter integration testing: https://docs.flutter.dev/testing/integration-tests
- Quran.ws printed-page source: https://quran.ws/
- Tanzil text source and terms: https://tanzil.net/docs/

## Warsh dataset reproducibility note

The live Quranpedia dump's `license.version` advanced to `2026-12-27`. The official `manifest.json` reports version `2026-12-27`, generated at `2026-12-27T03:32:04+00:00`, and the matching official `LICENSE.md` is version `2026-12-27`. The build script is pinned to that exact manifest version and requires the downloaded Mushaf 4 dump's own `license.version` to match it. It still validates all 114 surahs and complete 604-page coverage before producing the compact offline asset. This is a deliberate source-version pin, not an automatic accept-any-version rule. Any later manifest version change must be reviewed and pinned explicitly before a release build can proceed.
