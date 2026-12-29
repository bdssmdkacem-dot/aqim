#!/usr/bin/env python3
"""Prepare the lightweight offline Warsh Quran dataset for AQIM.

The release build downloads the official versioned Quranpedia mushaf-4 dump,
keeps only the fields needed by the reader, and writes a compact JSON asset.
No page PNGs are bundled or downloaded anymore.
"""

from __future__ import annotations

import gzip
import json
import time
import urllib.error
import urllib.request
from pathlib import Path

SOURCE_URL = "https://api.quranpedia.net/dumps/mushafs-4.json.gz"
MANIFEST_URL = "https://api.quranpedia.net/dumps/manifest.json"
SOURCE_PAGE = "https://quranpedia.net/dumps"
EXPECTED_VERSION = "2026-12-28"
OUT = Path("assets/quran/warsh.json")
PAGE_COUNT = 604
SURAH_COUNT = 114


def fetch_bytes(request: urllib.request.Request, *, timeout: int) -> bytes:
    # Retry transient CDN/rate-limit errors, but never switch to an unpinned
    # source or accept a different Quranpedia data version.
    for attempt in range(5):
        try:
            with urllib.request.urlopen(request, timeout=timeout) as response:
                return response.read()
        except urllib.error.HTTPError as error:
            if error.code not in (429, 500, 502, 503, 504) or attempt == 4:
                raise
        except (urllib.error.URLError, TimeoutError):
            if attempt == 4:
                raise
        time.sleep(2 ** attempt)
    raise RuntimeError("Unreachable Quranpedia retry state")


def fetch_json(url: str) -> dict:
    request = urllib.request.Request(
        url,
        headers={"User-Agent": "AQIM-build/2.0", "Accept": "application/json"},
    )
    value = json.loads(fetch_bytes(request, timeout=30).decode("utf-8"))
    if not isinstance(value, dict):
        raise SystemExit(f"Expected a JSON object from {url}")
    return value


def download() -> bytes:
    request = urllib.request.Request(
        SOURCE_URL,
        headers={"User-Agent": "AQIM-build/2.0", "Accept": "application/gzip"},
    )
    return fetch_bytes(request, timeout=60)


def main() -> None:
    manifest = fetch_json(MANIFEST_URL)
    manifest_version = manifest.get("version")
    if manifest_version != EXPECTED_VERSION:
        raise SystemExit(
            f"Unexpected Quranpedia manifest version: {manifest_version!r}; "
            f"expected the reviewed release {EXPECTED_VERSION!r}"
        )
    print(
        "Verified Quranpedia manifest: "
        f"{manifest_version} ({manifest.get('generated_at', 'timestamp unavailable')})"
    )

    print(f"Downloading Warsh Quran dataset from {SOURCE_URL}")
    payload = gzip.decompress(download())
    root = json.loads(payload.decode("utf-8"))

    if not isinstance(root, dict):
        raise SystemExit("Warsh dump is not a JSON object")

    license_info = root.get("license") or {}
    version = license_info.get("version") if isinstance(license_info, dict) else None
    if version != EXPECTED_VERSION:
        raise SystemExit(
            f"Unexpected Quranpedia dump version: {version!r}; "
            f"expected the reviewed release {EXPECTED_VERSION!r}"
        )
    print(f"Verified Quranpedia dump version: {version}")

    def extract_surahs(value):
        if isinstance(value, dict):
            direct = value.get("surahs")
            if isinstance(direct, list) and all(
                isinstance(item, dict) and isinstance(item.get("ayahs"), list)
                for item in direct
            ):
                return direct

            if isinstance(direct, dict):
                values = list(direct.values())
                if values and all(
                    isinstance(item, dict) and isinstance(item.get("ayahs"), list)
                    for item in values
                ):
                    return values

            for child in value.values():
                found = extract_surahs(child)
                if found is not None:
                    return found

        if isinstance(value, list):
            if value and all(
                isinstance(item, dict) and isinstance(item.get("ayahs"), list)
                for item in value
            ):
                return value
            for child in value:
                found = extract_surahs(child)
                if found is not None:
                    return found

        return None

    surahs = extract_surahs(root)
    if not isinstance(surahs, list) or len(surahs) != SURAH_COUNT:
        shape = type(root).__name__
        if isinstance(root, dict):
            shape += f" keys={list(root.keys())[:12]}"
        raise SystemExit(
            "Could not locate exactly 114 Warsh surahs in the Quranpedia dump "
            f"(root shape: {shape})"
        )

    compact_surahs = []
    seen_pages = set()
    total_ayahs = 0

    for raw_surah in surahs:
        number = int(raw_surah["id"])
        name = str(raw_surah["name"])
        ayahs = raw_surah.get("ayahs")
        if not isinstance(ayahs, list) or not ayahs:
            raise SystemExit(f"Warsh surah {number} has no ayahs")

        compact_ayahs = []
        for raw_ayah in ayahs:
            page = int(raw_ayah["page_number"])
            text = str(raw_ayah["text"]).strip()
            mapped = raw_ayah.get("number_in_hafs") or []
            mapped = [int(value) for value in mapped]
            if not 1 <= page <= PAGE_COUNT or not text or not mapped:
                raise SystemExit(
                    f"Invalid Warsh ayah in surah {number}: {raw_ayah.get('number')}"
                )
            seen_pages.add(page)
            compact_ayahs.append(
                {
                    "number": int(raw_ayah["number"]),
                    "page": page,
                    "text": text,
                    "number_in_hafs": mapped,
                }
            )
            total_ayahs += 1

        compact_surahs.append(
            {"number": number, "name": name, "ayahs": compact_ayahs}
        )

    if seen_pages != set(range(1, PAGE_COUNT + 1)):
        missing = sorted(set(range(1, PAGE_COUNT + 1)) - seen_pages)
        raise SystemExit(f"Warsh page map is incomplete; missing pages: {missing[:20]}")

    output = {
        "source": "Quranpedia.net",
        "sourceUrl": SOURCE_PAGE,
        "version": version or EXPECTED_VERSION,
        "mushafId": 4,
        "pageCount": PAGE_COUNT,
        "ayahCount": total_ayahs,
        "surahs": compact_surahs,
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(
        json.dumps(output, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    print(
        f"Warsh dataset ready: {total_ayahs} ayahs / "
        f"{PAGE_COUNT} pages / {SURAH_COUNT} surahs"
    )
    print(f"Source version: {output['version']}")


if __name__ == "__main__":
    main()
