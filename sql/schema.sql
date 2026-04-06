-- ============================================================
--  SCHÉMA POSTGRESQL — COV & HCHO — DOUALA
-- ============================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Opérateurs de terrain
CREATE TABLE operateurs (
  operateur_id  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  nom           TEXT NOT NULL,
  prenom        TEXT NOT NULL,
  institution   TEXT,
  role          TEXT CHECK (role IN ('chercheur','technicien','etudiant')),
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- Sites de mesure
CREATE TABLE sites_mesure (
  site_id        UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  nom_site       TEXT NOT NULL,
  arrondissement TEXT NOT NULL,
  latitude       FLOAT,
  longitude      FLOAT,
  type_zone      TEXT CHECK (type_zone IN ('résidentiel','commercial','industriel','mixte','décharge')),
  description    TEXT,
  altitude_m     FLOAT,
  created_at     TIMESTAMPTZ DEFAULT NOW()
);

-- Sources de combustion informelle
CREATE TABLE sources_combustion (
  source_id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  site_id           UUID REFERENCES sites_mesure(site_id),
  type_dechet       TEXT NOT NULL,
  superficie_m2     FLOAT,
  frequence_brulage TEXT,
  saison            TEXT CHECK (saison IN ('sèche','pluvieuse','toutes')),
  actif             BOOLEAN DEFAULT TRUE,
  observations      TEXT
);

-- Sessions de terrain
CREATE TABLE sessions_terrain (
  session_id     UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  site_id        UUID REFERENCES sites_mesure(site_id),
  operateur_id   UUID REFERENCES operateurs(operateur_id),
  date_debut     TIMESTAMPTZ NOT NULL,
  date_fin       TIMESTAMPTZ,
  saison         TEXT CHECK (saison IN ('sèche','pluvieuse')),
  conditions_meteo TEXT,
  notes          TEXT
);

-- Mesures COV
CREATE TABLE mesures_cov (
  mesure_id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  session_id        UUID REFERENCES sessions_terrain(session_id),
  date_heure        TIMESTAMPTZ NOT NULL,
  benzene_ugm3      FLOAT,
  toluene_ugm3      FLOAT,
  o_xylene_ugm3     FLOAT,
  m_xylene_ugm3     FLOAT,
  p_xylene_ugm3     FLOAT,
  ethylbenzene_ugm3 FLOAT,
  styrene_ugm3      FLOAT,
  naphtalene_ugm3   FLOAT,
  total_cov_ugm3    FLOAT,
  methode_analyse   TEXT CHECK (methode_analyse IN ('PID','GC-MS','DOAS','passif')),
  instrument_ref    TEXT,
  qualite_donnee    TEXT CHECK (qualite_donnee IN ('validée','brute','douteuse'))
);

-- Mesures Formaldéhyde
CREATE TABLE mesures_formaldehyde (
  hcho_id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  session_id      UUID REFERENCES sessions_terrain(session_id),
  date_heure      TIMESTAMPTZ NOT NULL,
  hcho_ugm3       FLOAT NOT NULL,
  hcho_ppb        FLOAT,
  methode_analyse TEXT CHECK (methode_analyse IN ('DNPH-HPLC','capteur électrochimique','DOAS','photoionisation')),
  instrument_ref  TEXT,
  qualite_donnee  TEXT CHECK (qualite_donnee IN ('validée','brute','douteuse'))
);

-- Paramètres météorologiques
CREATE TABLE parametres_meteo (
  meteo_id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  session_id            UUID REFERENCES sessions_terrain(session_id),
  date_heure            TIMESTAMPTZ NOT NULL,
  temperature_c         FLOAT,
  humidite_pct          FLOAT CHECK (humidite_pct BETWEEN 0 AND 100),
  vitesse_vent_ms       FLOAT,
  direction_vent_deg    FLOAT CHECK (direction_vent_deg BETWEEN 0 AND 360),
  pression_hpa          FLOAT,
  radiation_solaire_wm2 FLOAT
);

-- Valeurs de référence OMS
CREATE TABLE valeurs_reference (
  ref_id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  polluant        TEXT NOT NULL,
  valeur_oms      FLOAT,
  valeur_cameroun FLOAT,
  valeur_ue       FLOAT,
  unite           TEXT NOT NULL,
  periode         TEXT,
  source_reglementaire TEXT,
  updated_at      TIMESTAMPTZ DEFAULT NOW()
);

-- Données OMS de référence
INSERT INTO valeurs_reference (polluant, valeur_oms, unite, periode, source_reglementaire) VALUES
  ('Benzène',      1.7,   'µg/m³', 'annuelle',  'OMS 2021'),
  ('Formaldéhyde', 100.0, 'µg/m³', '30 min',    'OMS 2010'),
  ('Formaldéhyde', 6.0,   'µg/m³', 'annuelle',  'OMS 2021'),
  ('Toluène',      1000.0,'µg/m³', '1 semaine', 'OMS 2021'),
  ('Styrène',      70.0,  'µg/m³', '1 semaine', 'OMS 2021');

-- Analyses laboratoire
CREATE TABLE analyses_laboratoire (
  analyse_id       UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  session_id       UUID REFERENCES sessions_terrain(session_id),
  type_echantillon TEXT CHECK (type_echantillon IN ('air_actif','air_passif','PM2.5','PM10','sol')),
  laboratoire      TEXT NOT NULL,
  date_analyse     DATE NOT NULL,
  compose          TEXT NOT NULL,
  concentration    FLOAT,
  unite            TEXT,
  methode          TEXT,
  lod              FLOAT,
  loq              FLOAT,
  incertitude_pct  FLOAT
);

-- Index temporels
CREATE INDEX idx_cov_date    ON mesures_cov (date_heure DESC);
CREATE INDEX idx_hcho_date   ON mesures_formaldehyde (date_heure DESC);
CREATE INDEX idx_cov_session ON mesures_cov (session_id);
CREATE INDEX idx_hcho_session ON mesures_formaldehyde (session_id);