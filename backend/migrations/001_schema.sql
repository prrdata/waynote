-- Waynote Canonical Content Schema (PostgreSQL 16 + PostGIS)
-- Strict privacy boundary: NO user location history tables exist in this database.

CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

DO $$ BEGIN
  CREATE TYPE area_level AS ENUM ('country', 'city', 'district');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE place_category AS ENUM ('history', 'scenery', 'mall', 'food', 'experience');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE verification_state AS ENUM ('pending', 'verified', 'conflict', 'rejected');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE source_kind AS ENUM (
    'osm',
    'wikidata',
    'wikipedia',
    'wikivoyage',
    'official_tourism',
    'partner_disclosed',
    'google_places_live'
  );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS areas (
  id                TEXT PRIMARY KEY,
  parent_id         TEXT REFERENCES areas(id) ON DELETE RESTRICT,
  level             area_level NOT NULL,
  name_en           TEXT NOT NULL,
  name_ar           TEXT,
  subtitle_en       TEXT,
  subtitle_ar       TEXT,
  accent_hex_light  CHAR(7) NOT NULL,
  accent_hex_dark   CHAR(7) NOT NULL,
  landmark_key      TEXT NOT NULL,
  geom              geometry(MultiPolygon, 4326) NOT NULL,
  anchor_point      geometry(Point, 4326) NOT NULL,
  entry_radius_m    INTEGER NOT NULL DEFAULT 600 CHECK (entry_radius_m >= 100),
  exit_buffer_m     INTEGER NOT NULL DEFAULT 250 CHECK (exit_buffer_m >= 100),
  min_dwell_sec     INTEGER NOT NULL DEFAULT 300 CHECK (min_dwell_sec >= 60),
  license_class     TEXT NOT NULL,
  pack_region_id    TEXT NOT NULL,
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_areas_geom ON areas USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_areas_anchor ON areas USING GIST (anchor_point);
CREATE INDEX IF NOT EXISTS idx_areas_pack ON areas (pack_region_id, level);

CREATE TABLE IF NOT EXISTS places (
  id                TEXT PRIMARY KEY,
  area_id           TEXT NOT NULL REFERENCES areas(id) ON DELETE RESTRICT,
  category          place_category NOT NULL,
  name_en           TEXT NOT NULL,
  name_ar           TEXT,
  summary_en        TEXT NOT NULL,
  summary_ar        TEXT,
  geom              geometry(Point, 4326) NOT NULL,
  osm_ref           TEXT,
  wikidata_qid      TEXT,
  google_place_id   TEXT, -- Permanent reference allowed under Google Maps Platform ToS §3.2.3
  is_halal          BOOLEAN NOT NULL DEFAULT false,
  is_vegetarian     BOOLEAN NOT NULL DEFAULT false,
  is_sponsored      BOOLEAN NOT NULL DEFAULT false,
  sponsor_label     TEXT,
  offline_allowed   BOOLEAN NOT NULL DEFAULT true,
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (NOT is_sponsored OR (sponsor_label IS NOT NULL AND length(trim(sponsor_label)) > 0))
);
CREATE INDEX IF NOT EXISTS idx_places_geom ON places USING GIST (geom);
CREATE INDEX IF NOT EXISTS idx_places_area_cat ON places (area_id, category);

CREATE TABLE IF NOT EXISTS facts (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  subject_type        TEXT NOT NULL CHECK (subject_type IN ('area', 'place')),
  subject_id          TEXT NOT NULL,
  locale              TEXT NOT NULL DEFAULT 'en',
  fact_type           TEXT NOT NULL CHECK (fact_type IN (
                        'history', 'highlight', 'food', 'custom', 'scenery', 'hours', 'event'
                      )),
  claim_text          TEXT NOT NULL,
  confidence          NUMERIC(3,2) NOT NULL CHECK (confidence BETWEEN 0 AND 1),
  verification_status verification_state NOT NULL DEFAULT 'pending',
  independent_sources SMALLINT NOT NULL DEFAULT 0 CHECK (independent_sources >= 0),
  ai_summarized       BOOLEAN NOT NULL DEFAULT false,
  derived_from_ids    UUID[],
  check_cadence_days  INTEGER NOT NULL CHECK (check_cadence_days > 0),
  expires_at          TIMESTAMPTZ NOT NULL,
  last_verified_at    TIMESTAMPTZ NOT NULL,
  CHECK (fact_type <> 'history' OR verification_status <> 'verified' OR independent_sources >= 2),
  CHECK (NOT ai_summarized OR (derived_from_ids IS NOT NULL AND cardinality(derived_from_ids) > 0))
);
CREATE INDEX IF NOT EXISTS idx_facts_subject ON facts (subject_type, subject_id, locale);
CREATE INDEX IF NOT EXISTS idx_facts_expiry ON facts (expires_at);

CREATE TABLE IF NOT EXISTS fact_sources (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  fact_id               UUID NOT NULL REFERENCES facts(id) ON DELETE CASCADE,
  source_type           source_kind NOT NULL,
  source_name           TEXT NOT NULL,
  source_url            TEXT NOT NULL,
  license_id            TEXT NOT NULL,
  cache_allowed_offline BOOLEAN NOT NULL,
  max_cache_days        INTEGER,
  retrieved_at          TIMESTAMPTZ NOT NULL,
  content_hash          CHAR(64) NOT NULL,
  CHECK (source_type <> 'google_places_live' OR cache_allowed_offline = false)
);

CREATE TABLE IF NOT EXISTS fact_reviews (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  fact_id           UUID REFERENCES facts(id) ON DELETE SET NULL,
  reason            TEXT NOT NULL CHECK (reason IN ('source_conflict', 'low_confidence', 'user_report', 'ai_citation_fail')),
  details           JSONB NOT NULL,
  status            TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved', 'dismissed')),
  reviewer_id       TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  resolved_at       TIMESTAMPTZ
);

-- Strictly anonymous: no user_id, device_id, IP, or GPS trail stored.
CREATE TABLE IF NOT EXISTS mistake_reports (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  subject_type      TEXT NOT NULL CHECK (subject_type IN ('area', 'place')),
  subject_id        TEXT NOT NULL,
  category          TEXT NOT NULL CHECK (category IN ('hours', 'history', 'closed', 'dietary', 'pin', 'other')),
  note              TEXT,
  app_version       TEXT,
  pack_version      TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS city_packs (
  pack_id           TEXT NOT NULL,
  version           TEXT NOT NULL,
  sqlite_url        TEXT NOT NULL,
  pmtiles_url       TEXT NOT NULL,
  sha256            CHAR(64) NOT NULL,
  total_bytes       BIGINT NOT NULL,
  attributions_json JSONB NOT NULL,
  generated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (pack_id, version)
);
