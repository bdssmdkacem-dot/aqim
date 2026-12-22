# Aqim real-device acceptance matrix

This checklist is a release gate, not a substitute for CI. Run it on the final signed APK/AAB-derived build, on a real Android 13 device and at least one newer Android version. Record device model, Android version, app commit, test date, and pass/fail evidence.

## 1. Prayer times and Adhan

- [ ] Set a saved location in Morocco (Marrakech is a useful reference) and verify calculation method 21.
- [ ] Compare all five prayer times with a trusted AlAdhan result for the same coordinates, local date, and timezone.
- [ ] Verify offline calculation after disabling network access; compare local wall-clock times, especially on a Morocco GMT+1/GMT+0 transition date.
- [ ] With network enabled, allow the app to schedule both today's and tomorrow's Adhan alarms.
- [ ] Disable network after scheduling; verify the next-day safety alarms remain scheduled.
- [ ] Verify each prayer produces exactly one Adhan playback, not a second playback one hour later.
- [ ] Verify the current-day refresh does not erase tomorrow's alarms and the tomorrow refresh does not erase today's alarms.
- [ ] Reboot the device and verify both native Adhan alarm sets and native pre-prayer alarm sets are restored without opening Aqim.
- [ ] Change the device timezone and verify pre-prayer alarm wall-clock times are restored for the same local date, with expired alarms discarded.
- [ ] Change the selected Adhan sound and verify today's and tomorrow's alarms use the selected sound.
- [ ] Disable Adhan and verify all native Adhan alarm IDs, including tomorrow's safety IDs, are canceled.
- [ ] Verify pre-prayer alerts remain separate from Adhan audio and do not play the Adhan recording.

## 2. Post-prayer check-in

- [ ] Verify one check-in notification is scheduled after each prayer using the selected delay.
- [ ] Verify the user can change the delay and disable all check-ins.
- [ ] When check-ins are disabled, verify today's and tomorrow's check-in IDs are canceled while Adhan alarms remain enabled.
- [ ] Verify the three outcomes: performed on time, performed as qada, and not performed yet.
- [ ] Verify the reason is optional and the user can record a missed status without changing the qada balance.
- [ ] Verify the user can explicitly add a missed prayer to the matching qada balance, and repeating the action does not add it twice.
- [ ] Verify marking a prayer as performed on time does not silently create or complete qada debt.

## 3. Qada tracker and daily plan

- [ ] Enter and edit a historical balance independently for Fajr, Dhuhr, Asr, Maghrib, and Isha.
- [ ] Verify completed qada reduces only the matching prayer's remaining balance.
- [ ] Verify undo restores the exact previous balance and does not reopen or double-count an unrelated missed entry.
- [ ] Verify the daily target, estimated finish time, pause/resume, and reminder time persist after app restart.
- [ ] Verify the optional reminder is silent, has no vibration, and uses inexact scheduling (delivery may be approximate).
- [ ] Verify the reminder skips the current day after the daily target is met, resumes the next day, and stops when the plan is paused or the balance reaches zero.
- [ ] Deny notification permission, verify the app explains that reminders cannot be delivered, then grant permission and verify scheduling works.
- [ ] Reboot the device and verify the qada reminder is restored.

## 4. Quran and Mushaf

- [ ] Verify Hafs and Warsh page artwork on pages 1, 2, and 3, including the complete printed ornaments and frame.
- [ ] Verify opening-page fitting does not clip any visible artwork and ayah hit regions remain aligned.
- [ ] Verify page turning, RTL navigation, surah transitions, juz/hizb boundaries, and late pages.
- [ ] Verify ayah taps map to the correct surah and ayah in both riwayas.
- [ ] Verify a cached page opens offline and an uncached page displays a clear offline fallback.
- [ ] Verify Quran source credits and the Tanzil license notice are visible from the app.

## 5. Privacy, audio rights, and release integrity

- [ ] Verify UMP accept, decline, revoke, and privacy-options flows on applicable regions.
- [ ] Verify the published privacy policy matches the actual location, advertising, notification, qada, and Android Auto Backup behavior.
- [ ] Reconcile the Play Data Safety form with the current manifest, SDKs, and privacy policy.
- [ ] Verify every bundled audio recording has documented commercial redistribution rights or is excluded/replaced.
- [ ] Verify the installed APK signature matches the expected release certificate.
- [ ] Record AAB/APK sizes and compare them with the previous production release.

## Test evidence

For every failed item, attach:
- device model and Android version;
- app commit SHA and build artifact;
- exact date, timezone, location, and network state;
- notification/alarm ID or screen involved;
- expected result, actual result, and a screenshot/log where possible.

Do not mark the app commercially ready while any critical item above is unverified.
