# Aqim release asset-size audit

Baseline source: PR #17 hardening branch, commit `7a09058b3532504fb721c93e6dce37953e4757d4`.
Artifact: GitHub Actions run [50164506824](https://github.com/bdssmdkacem-dot/aqim/actions/runs/50164506824).
This is a pre-daily-plan build used as an asset baseline; qada UI and documentation changes do not alter bundled audio assets.

## Artifact sizes

- Release AAB: 118,191,140 bytes (about 112.7 MiB).
- Universal release APK: 138,609,299 bytes (about 132.2 MiB).
- Artifact ZIP containing both: 214,129,900 bytes.

The AAB is not the same as the Play-delivered install size. An Android App Bundle contains device-targeted assets and native libraries; Google Play generates optimized APKs for each device configuration.

## Qada daily-plan validation build

The successful validation-only build containing the lifetime qada tracker and new daily plan (run [50168358120](https://github.com/bdssmdkacem-dot/aqim/actions/runs/50168358120)) produced:
- Release AAB: 118,212,354 bytes.
- Universal release APK: 138,707,727 bytes.

Compared with the PR #17 hardening baseline, the qada UI/plan adds approximately 21 KiB to the AAB and 96 KiB to the universal APK. The validation run passed formatting, analyze, tests, signing-certificate verification, AAB, and APK build.

## Quran branch comparison

The successful PR #21 build from run [50164531746](https://github.com/bdssmdkacem-dot/aqim/actions/runs/50164531746) produced:
- Release AAB: 118,887,867 bytes.
- Universal release APK: 140,185,707 bytes.

Compared with the PR #17 baseline above, the Quran branch adds about 0.66 MiB to the AAB and 1.50 MiB to the universal APK. This is a modest increase for the added Quran page assets; it does not explain the much larger audio footprint.

## AAB content breakdown

| Group | Uncompressed | Compressed | Notes |
|---|---:|---:|---|
| Bundle metadata | 84.24 MiB | 20.99 MiB | Includes mapping and native debug symbols; not installed as app content |
| Native libraries | 65.71 MiB | 27.54 MiB | Includes multiple ABIs; a device receives only compatible ABI splits |
| Adhan audio | 27.99 MiB | 27.17 MiB | Nine selectable MP3 files |
| Other audio | 29.23 MiB | 28.48 MiB | 67 MP3 files for adhkar and related content |
| Quran text | 2.98 MiB | 0.61 MiB | Uthmani text and Warsh data |
| Other base-module files | 12.36 MiB | 7.78 MiB | Flutter assets, resources and app code |

## Quran SVG page-cache storage footprint

The upstream Quran.ws GitHub tree currently contains 604 SVG pages and 604 ayah-region JSON files per riwaya. The raw repository sizes for the two KFQC editions are approximately:
- Hafs: 356.65 MiB for SVG plus JSON.
- Warsh: 330.55 MiB for SVG plus JSON.

These are raw repository bytes, not a compressed CDN transfer estimate. They are not bundled in the AAB. `MushafPageCache` downloads only the page the user opens and caches the SVG and hit-region metadata in app-private storage; if a page is not cached and the device is offline, the reader falls back to Quran text.

Engineering decision:
- Do not bundle or automatically download all 1,208 pages for both riwayas.
- Preserve on-demand caching and the text fallback.
- A future cache manager may show per-riwaya cache size and let users clear cached pages or prefetch a selected surah/juz explicitly.
- Any bulk-download option must show an estimated storage requirement and require an explicit user action.

## Audio inspection

A static inspection of the AAB's MP3 streams found:
- The nine selectable Adhan files total about 26.7 MiB on disk. Their bitrates range from roughly 68 to 192 kbit/s.
- The 67 other MP3 files total about 27.9 MiB on disk. Most short adhkar clips are already mono at 128 kbit/s; a few longer files are stereo or 192 kbit/s.
- MP3 data is already compressed, so ZIP compression barely reduces these assets.

This does not establish which recordings can legally be redistributed or safely removed. Keep all current audio selections intact until usage and licensing are verified.

## Final stacked release candidate (PR #26)

The completed PR #26 build [run 50171665427](https://github.com/bdssmdkacem-dot/aqim/actions/runs/50171665427) includes the current hardening base, lifetime qada tracker, daily qada plan, Hafs/Warsh SVG reader, and offline text fallback:
- Release AAB: 118,934,165 bytes (113.42 MiB).
- Universal release APK: 140,349,535 bytes (133.85 MiB).
- Signing-certificate verification passed and both artifacts were uploaded.

The universal APK includes multiple ABIs; Google Play generates device-targeted APKs from the AAB. These file sizes are not a claim about the final per-device Play download size.

## Engineering decision

Do not delete audio files based on size alone. The settings screen exposes six non-Fajr Adhan choices and three Fajr choices; the native alarm service loads the selected asset from the bundled Flutter assets. All nine are currently part of the offline selection experience.

The next safe size-reduction candidate is an optional audio-pack architecture:
1. Keep at least one default Adhan for non-Fajr prayers and one default Fajr Adhan bundled and available offline.
2. Keep the currently selected sound available offline once selected; download optional alternatives only after explicit user choice.
3. Keep pre-prayer alarm sounds required for notifications bundled.
4. Store downloaded audio in app-private storage, verify file size and SHA-256, use atomic writes, and fall back to the bundled default if a download is incomplete or missing.
5. Keep adhkar playback functional offline for content already downloaded; make any additional recitation packs opt-in.
6. Audit licenses and attribution for every audio file before redistribution.

This architecture is a future implementation gate, not an implemented feature. No audio assets were removed in this audit. Do not change Adhan scheduling or playback behavior as part of a size-only cleanup.
