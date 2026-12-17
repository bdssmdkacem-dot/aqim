# Aqim pre-release validation gate

This checklist is for the release candidate built from the parent hardening branch.

## Automated checks
- [ ] Dart formatting verification
- [ ] Flutter analyze
- [ ] Full Flutter test suite, including qada lifetime-balance and daily-plan tests
- [ ] Lightweight Quran asset verification
- [ ] Android release AAB build
- [ ] AAB signing certificate matches the expected release certificate
- [ ] Android release APK build
- [ ] Release artifacts uploaded and downloadable

## Manual review before publication
- [ ] Prayer-time calculations checked for Morocco and at least one non-Morocco timezone, including offline mode and date rollover
- [ ] Adhan schedules checked across timezone changes, reboot, and connectivity loss
- [ ] Hafs and Warsh page rendering, ayah hit targets, audio selection, and offline reopening reviewed
- [ ] Qada lifetime balance, undo, daily target, pause/resume, and estimated duration reviewed
- [ ] Narrow-screen and large-font layouts reviewed
- [ ] AdMob consent flow and existing placements verified without increasing ad intrusion
- [ ] Data safety declarations and privacy policy reconciled with actual location, ads, and network behavior
- [ ] Store listing copy, screenshots, and release notes reviewed against the shipped build
- [ ] No signing, package ID, notification, or ad-placement changes without explicit approval

A checked automated gate does not replace real-device testing. Publication remains a separate, explicit approval step.
