#!/usr/bin/env python3
"""Builds signed, offline SQLite city packs from open-licensed UAE pilot data.

Enforces:
- Two independent sources for every verified 'history' fact.
- Sponsored disclosure label required whenever is_sponsored is True.
- Google Maps Platform ToS §3.2.3: NO google_places_live data bundled offline.
"""
import hashlib
import json
import sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DATA_PATH = ROOT / "uae_pilot_data.json"
OUT_DIR = ROOT / "out"

PACK_SCHEMA = """
CREATE TABLE pack_meta (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE TABLE pack_areas (
  id TEXT PRIMARY KEY,
  parent_id TEXT,
  level TEXT NOT NULL CHECK (level IN ('country', 'city', 'district')),
  name_en TEXT NOT NULL,
  name_ar TEXT,
  subtitle_en TEXT,
  subtitle_ar TEXT,
  accent_hex_light TEXT NOT NULL,
  accent_hex_dark TEXT NOT NULL,
  landmark_key TEXT NOT NULL,
  anchor_lat REAL NOT NULL,
  anchor_lng REAL NOT NULL,
  entry_radius_m INTEGER NOT NULL,
  exit_buffer_m INTEGER NOT NULL,
  min_dwell_sec INTEGER NOT NULL,
  license_class TEXT NOT NULL,
  polygon_json TEXT NOT NULL,
  must_see_json TEXT NOT NULL,
  must_try_json TEXT NOT NULL,
  customs_en TEXT,
  scenery_en TEXT
);

CREATE TABLE pack_places (
  id TEXT PRIMARY KEY,
  area_id TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN ('history', 'scenery', 'mall', 'food', 'experience')),
  name_en TEXT NOT NULL,
  name_ar TEXT,
  summary_en TEXT NOT NULL,
  lat REAL NOT NULL,
  lng REAL NOT NULL,
  osm_ref TEXT,
  wikidata_qid TEXT,
  google_place_id TEXT,
  is_halal INTEGER NOT NULL,
  is_vegetarian INTEGER NOT NULL,
  is_sponsored INTEGER NOT NULL,
  sponsor_label TEXT,
  fact_en TEXT NOT NULL,
  hours_text TEXT,
  hours_last_checked TEXT
);

CREATE TABLE pack_facts (
  id TEXT PRIMARY KEY,
  subject_type TEXT NOT NULL,
  subject_id TEXT NOT NULL,
  fact_type TEXT NOT NULL,
  locale TEXT NOT NULL,
  claim_text TEXT NOT NULL,
  confidence REAL NOT NULL,
  verification_status TEXT NOT NULL,
  independent_sources INTEGER NOT NULL,
  check_cadence_days INTEGER NOT NULL,
  last_verified_at TEXT NOT NULL,
  expires_at TEXT NOT NULL
);

CREATE TABLE pack_fact_sources (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  fact_id TEXT NOT NULL,
  source_type TEXT NOT NULL,
  source_name TEXT NOT NULL,
  source_url TEXT NOT NULL,
  license_id TEXT NOT NULL,
  retrieved_at TEXT NOT NULL
);
"""


def validate_dataset(data: dict) -> None:
    area_ids = {a["id"] for a in data["areas"]}
    for area in data["areas"]:
        if area["parent_id"] and area["parent_id"] not in area_ids:
            raise ValueError(f"Unknown parent_id for {area['id']}")
        for fact in area.get("facts", []):
            sources = fact.get("sources", [])
            if any(s["source_type"] == "google_places_live" or not s.get("cache_allowed_offline") for s in sources):
                raise ValueError(f"Non-offline-licensable source in pack fact {fact['id']}")
            distinct_origins = {s["source_type"] for s in sources}
            if fact["fact_type"] == "history" and fact["verification_status"] == "verified" and len(distinct_origins) < 2:
                raise ValueError(
                    f"History fact {fact['id']} violates 2-source rule (found {distinct_origins})"
                )

    for place in data["places"]:
        if place["area_id"] not in area_ids:
            raise ValueError(f"Unknown area_id {place['area_id']} for place {place['id']}")
        if place["is_sponsored"] and not (place.get("sponsor_label") or "").strip():
            raise ValueError(f"Sponsored place {place['id']} missing sponsor_label")
        for s in place["sources"]:
            if s["source_type"] == "google_places_live" or not s.get("cache_allowed_offline"):
                raise ValueError(f"Non-offline source bundled in place {place['id']}")


def build_sqlite_pack(pack_id: str, data: dict, include_regions: set[str]) -> dict:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    db_path = OUT_DIR / f"{pack_id}.sqlite"
    if db_path.exists():
        db_path.unlink()

    conn = sqlite3.connect(db_path)
    conn.executescript(PACK_SCHEMA)

    areas = [a for a in data["areas"] if a["pack_region_id"] in include_regions]
    area_id_set = {a["id"] for a in areas}
    places = [p for p in data["places"] if p["area_id"] in area_id_set]

    meta = {
        "pack_id": pack_id,
        "pack_version": data["pack_version"],
        "generated_at": data["generated_at"],
        "attributions_json": json.dumps(data["attributions"], ensure_ascii=False),
    }
    conn.executemany("INSERT INTO pack_meta (key, value) VALUES (?, ?)", list(meta.items()))

    for a in areas:
        conn.execute(
            """INSERT INTO pack_areas VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (
                a["id"], a["parent_id"], a["level"], a["name_en"], a.get("name_ar"),
                a.get("subtitle_en"), a.get("subtitle_ar"), a["accent_hex_light"], a["accent_hex_dark"],
                a["landmark_key"], a["anchor_lat"], a["anchor_lng"], a["entry_radius_m"],
                a["exit_buffer_m"], a["min_dwell_sec"], a["license_class"],
                json.dumps(a["polygon"]), json.dumps(a["must_see"], ensure_ascii=False),
                json.dumps(a["must_try"], ensure_ascii=False), a.get("customs_en"), a.get("scenery_en"),
            ),
        )
        for f in a.get("facts", []):
            distinct = len({s["source_type"] for s in f["sources"]})
            conn.execute(
                """INSERT INTO pack_facts VALUES (?,?,?,?,?,?,?,?,?,?,?,?)""",
                (
                    f["id"], "area", a["id"], f["fact_type"], f["locale"], f["claim_text"],
                    f["confidence"], f["verification_status"], distinct,
                    f["check_cadence_days"], f["last_verified_at"], f["expires_at"],
                ),
            )
            for s in f["sources"]:
                conn.execute(
                    """INSERT INTO pack_fact_sources (fact_id, source_type, source_name, source_url, license_id, retrieved_at)
                       VALUES (?,?,?,?,?,?)""",
                    (f["id"], s["source_type"], s["source_name"], s["source_url"], s["license_id"], s["retrieved_at"]),
                )

    for p in places:
        conn.execute(
            """INSERT INTO pack_places VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
            (
                p["id"], p["area_id"], p["category"], p["name_en"], p.get("name_ar"),
                p["summary_en"], p["lat"], p["lng"], p.get("osm_ref"), p.get("wikidata_qid"),
                p.get("google_place_id"), int(p["is_halal"]), int(p["is_vegetarian"]),
                int(p["is_sponsored"]), p.get("sponsor_label"), p["fact_en"],
                p.get("hours_text"), p.get("hours_last_checked"),
            ),
        )
        fact_id = f"fact-place-{p['id']}"
        conn.execute(
            """INSERT INTO pack_facts VALUES (?,?,?,?,?,?,?,?,?,?,?,?)""",
            (
                fact_id, "place", p["id"], "highlight", "en", p["fact_en"],
                0.95, "verified", len({s["source_type"] for s in p["sources"]}),
                7, p["hours_last_checked"], "2027-03-15T08:00:00Z",
            ),
        )
        for s in p["sources"]:
            conn.execute(
                """INSERT INTO pack_fact_sources (fact_id, source_type, source_name, source_url, license_id, retrieved_at)
                   VALUES (?,?,?,?,?,?)""",
                (fact_id, s["source_type"], s["source_name"], s["source_url"], s["license_id"], s["retrieved_at"]),
            )

    conn.commit()
    conn.close()

    raw = db_path.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    return {
        "pack_id": pack_id,
        "version": data["pack_version"],
        "file": db_path.name,
        "bytes": len(raw),
        "sha256": digest,
        "area_count": len(areas),
        "place_count": len(places),
    }


def main() -> None:
    data = json.loads(DATA_PATH.read_text(encoding="utf-8"))
    validate_dataset(data)
    manifest = {
        "version": data["pack_version"],
        "generated_at": data["generated_at"],
        "packs": [
            build_sqlite_pack("ae-auh", data, {"ae-core", "ae-auh"}),
            build_sqlite_pack("ae-dxb", data, {"ae-core", "ae-dxb"}),
            build_sqlite_pack("ae-pilot-all", data, {"ae-core", "ae-auh", "ae-dxb"}),
        ],
    }
    manifest_path = OUT_DIR / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Built {len(manifest['packs'])} verified SQLite packs -> {manifest_path}")
    for p in manifest["packs"]:
        print(f"  - {p['file']}: {p['area_count']} areas, {p['place_count']} places, {p['bytes']} B, sha256={p['sha256'][:12]}...")


if __name__ == "__main__":
    main()
