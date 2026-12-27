#!/usr/bin/env python3
"""Fetch and verify Tanzil Uthmani-all v1.1 for Aqim.

The Quran payload is copied verbatim from the Tanzil-derived corpus. This
script must never normalize, strip, replace, or otherwise rewrite Quran text.
"""
import json
import time
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

# Uthmani-all is the full Uthmani variant in the Tanzil-derived corpus.
# Pin the mirror to a reviewed immutable commit; never build against a moving
# main branch. The payload itself is still verified as Tanzil Uthmani 1.1.
SOURCE_URL = "https://raw.githubusercontent.com/dotquran/corpus/c23f5cec2e95e253dc450bd0f34d09e37ba40fac/processed/uthmani-all/quran-uthmani-all.json"
OUTPUT = Path("assets/quran/quran-uthmani.txt")
EXPECTED_AYAT = 6236

def fetch_bytes(request: Request, *, timeout: int = 60) -> bytes:
    # Public corpus mirrors occasionally return transient 429/5xx responses.
    # Retry those without ever falling back to an unpinned or alternate corpus.
    for attempt in range(5):
        try:
            with urlopen(request, timeout=timeout) as response:
                return response.read()
        except HTTPError as error:
            if error.code not in (429, 500, 502, 503, 504) or attempt == 4:
                raise
        except (URLError, TimeoutError):
            if attempt == 4:
                raise
        time.sleep(2 ** attempt)
    raise RuntimeError("Unreachable Tanzil retry state")


request = Request(SOURCE_URL, headers={"User-Agent": "Aqim/1.0"})
data = json.loads(fetch_bytes(request).decode("utf-8"))

metadata = data.get("metadata", {})
if metadata.get("source") != "Tanzil Project":
    raise SystemExit(f"Unexpected Quran source: {metadata.get('source')!r}")
if metadata.get("version") != "Uthmani, Version 1.1":
    raise SystemExit(f"Unexpected Quran version: {metadata.get('version')!r}")

lines = []
seen = set()
for surah in data.get("surahs", []):
    surah_number = int(surah["number"])
    for ayah in surah.get("ayahs", []):
        ayah_number = int(ayah["number"])
        if ayah_number == 0:
            continue
        quran_text = ayah["text"]
        if not isinstance(quran_text, str) or not quran_text:
            raise SystemExit(f"Empty Quran text at {surah_number}:{ayah_number}")
        key = (surah_number, ayah_number)
        if key in seen:
            raise SystemExit(f"Duplicate ayah key: {surah_number}:{ayah_number}")
        seen.add(key)
        # Preserve the Quran payload exactly. Marks are metadata and are not
        # injected into the source text; the app renders sajda separately.
        lines.append(f"{surah_number}|{ayah_number}|{quran_text}")

if len(lines) != EXPECTED_AYAT:
    raise SystemExit(f"Tanzil integrity check failed: expected {EXPECTED_AYAT} ayat, got {len(lines)}")
if lines[0].split("|", 2)[:2] != ["1", "1"]:
    raise SystemExit("Unexpected first ayah in Tanzil file")
if lines[-1].split("|", 2)[:2] != ["114", "6"]:
    raise SystemExit("Unexpected last ayah in Tanzil file")

OUTPUT.parent.mkdir(parents=True, exist_ok=True)
OUTPUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(f"Verified Tanzil Uthmani-all v1.1: {len(lines)} ayat -> {OUTPUT}")
