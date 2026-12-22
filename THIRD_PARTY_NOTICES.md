# Third-party notices

## Quran.ws Quran SVG Mushaf pages

Aqim downloads individual Hafs and Warsh SVG Mushaf pages and their ayah
hit-region metadata from the immutable Quran.ws release `v1.1.1`:

`https://cdn.quran.ws/svg/pages/v1.1.1/{hafs-kfqc,warsh-kfqc}/NNN.svg`
`https://cdn.quran.ws/svg/pages/v1.1.1/{hafs-kfqc,warsh-kfqc}/NNN.json`

Upstream project: https://github.com/quran-ws/quran-svg

The upstream project's ayah polygon metadata and page-coordinate layer are
licensed under Creative Commons Attribution 4.0 International (CC BY 4.0);
the upstream project waives attribution for use inside a product. Its
rendering/build tools are MIT licensed.

The page artwork is derived from the King Fahd Glorious Qur'an Printing
Complex (KFQC) digital Mushaf editions. The Complex's published usage terms
permit digital publishing and use in software, websites, media, and similar
digital intermediates. All original artwork rights remain with the Complex.
The upstream repository's NOTICE and licensing documentation are the
authoritative references for the complete terms:

- https://github.com/quran-ws/quran-svg/blob/main/NOTICE.md
- https://quran.ws/docs/reference/licensing/

Aqim preserves the original SVG page artwork and its viewBox without cropping
or re-typesetting. The JSON polygon layer is used only to map a touch position
to the corresponding surah and ayah.

## Tanzil Uthmani Quran text

The Hafs Uthmani text is sourced from the Tanzil Project, Uthmani Version 1.1,
through the verbatim mirror in the dotquran/corpus repository. The source
corpus is pinned to commit
`c23f5cec2e95e253dc450bd0f34d09e37ba40fac` so builds do not silently change
the source revision. Aqim preserves the Quran text verbatim and does not
normalize or rewrite it.

Tanzil requires its source to be clearly identified in the app and a link to
https://tanzil.net so users can track text updates. Its copyright and terms
must accompany the text in the shipped product:

- https://tanzil.net/docs/Text_License
- https://tanzil.net/pub/download/

## Quranpedia Warsh Quran text

The Warsh text is prepared from Quranpedia's official Mushaf 4 dump
(`mushafs-4.json.gz`). The build verifies dump version `2026-12-22` and
fails closed if the upstream version changes before it has been reviewed.
Quranpedia states that use inside apps does not require attribution; this
notice is retained for provenance and auditability.

- https://quranpedia.net/dumps
- https://quranpedia.net/dumps/manifest.json

## OpenStreetMap data

Aqim uses OpenStreetMap data through the Overpass API for nearby-mosque
searches and Nominatim for reverse geocoding of device coordinates.

Attribution is displayed beside the location and mosque results:

© OpenStreetMap contributors — data available under the Open Database
License (ODbL).

- Copyright and licence: https://www.openstreetmap.org/copyright
- Attribution guidelines: https://osmfoundation.org/wiki/Licence/Attribution_Guidelines
- Nominatim usage policy: https://operations.osmfoundation.org/policies/nominatim/
