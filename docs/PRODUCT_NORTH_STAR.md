# Aqim product north star

## Product objective

Aqim is not a sequence of version updates. The objective is to build a dependable, complete, easy-to-use prayer and Quran companion that earns user trust, supports long-term retention, and can sustain itself financially without weakening its core religious experience.

A release is only a delivery milestone. It is not proof that the product is commercially ready.

## Product promises

1. **Prayer reliability first**
   - Prayer times must be explainable, location-aware, and usable offline with clear estimated-time labeling.
   - Adhan and prayer reminders must survive app restarts, reboots, date rollover, connectivity loss, and timezone changes.
   - A prayer must never play twice because of overlapping schedulers or stale alarms.

2. **Gentle, user-controlled habit support**
   - Prayer check-ins are optional, neutral, editable, and easy to disable.
   - Aqim records only the status the user chooses; it must not claim to know whether a prayer was performed.
   - Missed-prayer reasons are optional.
   - Qada balances are editable per prayer. Adding a missed prayer to the balance is an explicit user choice.
   - Daily qada targets and reminders are optional, adjustable, pausable, and never framed as guilt or a religious ruling.

3. **Quran integrity**
   - Hafs and Warsh content must match their verified sources.
   - Mushaf pages must preserve the complete printed artwork, page order, and correct ayah hit regions.
   - Offline behavior and source attribution must be clear.

4. **Privacy and user control**
   - Keep qada and prayer-status records local unless a future, separately reviewed feature explicitly changes this.
   - Explain location, advertising, consent, notification, and Android backup behavior accurately.
   - Never add analytics or data collection silently.

5. **Sustainable, respectful monetization**
   - Keep the existing AdMob implementation stable unless a separately reviewed change is approved.
   - Do not place intrusive ads in prayer, Quran reading, recitation, or adhkar flows.
   - Improve store relevance, conversion, reliability, and retention before increasing ad exposure or buying traffic.
   - Review revenue alongside retention and user experience, not in isolation.

6. **Growth through evidence**
   - Use accurate localized Play listings and screenshots captured from the exact release candidate.
   - Establish a measured baseline before setting numeric growth targets.
   - Do not manufacture installs, ratings, reviews, or engagement.

## Commercial readiness rule

Do not merge or publish solely because CI is green. Commercial readiness requires all of the following evidence:

- Automated formatting, analysis, regression tests, release build, and signing-certificate checks pass on the final code head.
- Real-device acceptance passes for notifications, offline behavior, reboot, timezone/date rollover, battery restrictions, audio, and narrow-screen usability.
- Hafs and Warsh visual verification passes across opening pages, page transitions, boundaries, and late pages.
- Privacy policy, UMP, SDK disclosures, and Play Data safety answers match the exact release artifact.
- Commercial redistribution rights are documented for every bundled audio recording.
- Play listing claims and screenshots match the tested production build.
- A post-release measurement plan exists for conversion, retention, stability, and sustainable ad revenue.

If any evidence is missing, keep the release candidate in draft and state the unresolved gate plainly.
