# Aqim commercial measurement plan

This is a measurement framework, not a set of invented growth targets. Establish a fresh 28-day baseline after the first validated release, then set targets from observed traffic and retention.

## Acquisition — Google Play Console
Track weekly and by country/language:
- Store listing impressions
- Store listing visitors
- Acquisition / install clicks
- Visitor-to-install conversion
- First opens and retained users
- Organic search versus browse/referral sources where available

Decision rule: improve listing relevance and clarity before increasing ad density or buying traffic. Use the Arabic and English listing variants consistently with their localized screenshots.

## Activation and retention
Track:
- First successful prayer-time calculation and saved location
- First prayer reminder/Adhan schedule successfully installed
- First Quran page opened and first recitation played
- First adhkar session
- Missed-prayer check-in opt-in rate, share of missed statuses explicitly added to qada, qada tracker setup rate, daily-plan/reminder opt-in rate, and completion activity
- D1, D7, and D30 retention cohorts

Decision rule: improve the first-session path and core prayer/Quran reliability when acquisition rises but early retention does not.

## Monetization — AdMob
Track separately for each existing placement:
- Ad requests, matched requests, match rate, and show rate
- Impressions, eCPM, estimated earnings, and revenue per active user
- Banner/interstitial contribution and frequency
- Consent status distribution and privacy-options usage

Decision rule: optimize relevance, stability, and eligible traffic first. Do not add placements or increase ad frequency in prayer, Quran, recitation, or adhkar flows. Revenue per active user and retention matter more than raw impression volume.

## Quality guardrails
Review:
- Crash-free users and ANRs
- Startup time, memory behavior, and background/notification reliability
- Prayer-time correctness and Adhan duplicate/missed playback reports
- App download size and device-specific delivery size
- UMP consent behavior and Data safety/privacy-policy consistency

## Experiment order
1. Establish a baseline after the release candidate is stable.
2. Test localized store-listing text and screenshot sequence; change one major variable at a time.
3. Review conversion by locale and acquisition source, not only global totals.
4. Only then consider paid acquisition, with a defined budget and retention/revenue measurement.
5. Never use incentives or artificial engagement to inflate installs, ratings, or reviews.

No numeric target is assigned until a new baseline is available. Avoid interpreting very small sample sizes as statistically reliable results.
