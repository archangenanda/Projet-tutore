-- ============================================================
--  DONNÉES DE TEST — Site Nyalla · DoualaAirWatch
-- ============================================================

-- Opérateur
INSERT INTO operateurs (nom, prenom, institution, role) VALUES
  ('Researcher', 'Marie', 'Université de Douala', 'chercheur');

-- Site Nyalla
INSERT INTO sites_mesure (nom_site, arrondissement, latitude, longitude, type_zone, description) VALUES
  ('Génie Militaire Nyalla', 'Douala V', 4.0503, 9.7678, 'résidentiel',
   'Site de combustion informelle — quartier Nyalla, proximité zone militaire');

-- Session de terrain
INSERT INTO sessions_terrain (site_id, operateur_id, date_debut, date_fin, saison, conditions_meteo)
SELECT
  s.site_id,
  o.operateur_id,
  '2025-01-15 06:00:00+01',
  '2025-01-15 18:00:00+01',
  'sèche',
  'Ciel dégagé, vent faible NE'
FROM sites_mesure s, operateurs o
WHERE s.nom_site = 'Génie Militaire Nyalla'
  AND o.nom = 'Researcher';

-- Mesures COV (données simulées réalistes pour Nyalla)
INSERT INTO mesures_cov (session_id, date_heure, benzene_ugm3, toluene_ugm3,
  o_xylene_ugm3, m_xylene_ugm3, p_xylene_ugm3, ethylbenzene_ugm3,
  styrene_ugm3, naphtalene_ugm3, total_cov_ugm3, methode_analyse, qualite_donnee)
SELECT
  st.session_id,
  '2025-01-15 06:00:00+01'::timestamptz + (n || ' minutes')::interval,
  round((3.5 + random() * 5)::numeric, 3),
  round((12.0 + random() * 10)::numeric, 3),
  round((4.0 + random() * 4)::numeric, 3),
  round((3.5 + random() * 3)::numeric, 3),
  round((2.0 + random() * 2)::numeric, 3),
  round((3.0 + random() * 3)::numeric, 3),
  round((1.5 + random() * 2)::numeric, 3),
  round((0.8 + random() * 1)::numeric, 3),
  round((30.0 + random() * 20)::numeric, 3),
  'PID',
  'validée'
FROM sessions_terrain st
JOIN sites_mesure s USING (site_id)
CROSS JOIN generate_series(0, 700, 30) AS n
WHERE s.nom_site = 'Génie Militaire Nyalla';

-- Mesures Formaldéhyde HCHO (Temtop LKC-1000S+)
INSERT INTO mesures_formaldehyde (session_id, date_heure, hcho_ugm3, hcho_ppb,
  methode_analyse, qualite_donnee)
SELECT
  st.session_id,
  '2025-01-15 06:00:00+01'::timestamptz + (n || ' minutes')::interval,
  round((7.0 + random() * 8)::numeric, 3),
  round(((7.0 + random() * 8) / 1.228)::numeric, 3),
  'capteur électrochimique',
  'validée'
FROM sessions_terrain st
JOIN sites_mesure s USING (site_id)
CROSS JOIN generate_series(0, 700, 30) AS n
WHERE s.nom_site = 'Génie Militaire Nyalla';

-- Paramètres météo
INSERT INTO parametres_meteo (session_id, date_heure, temperature_c,
  humidite_pct, vitesse_vent_ms, direction_vent_deg, pression_hpa)
SELECT
  st.session_id,
  '2025-01-15 06:00:00+01'::timestamptz + (n || ' minutes')::interval,
  round((28.0 + random() * 8)::numeric, 1),
  round((65.0 + random() * 20)::numeric, 1),
  round((1.0 + random() * 3)::numeric, 2),
  round((30.0 + random() * 60)::numeric, 1),
  round((1013.0 + random() * 5)::numeric, 1)
FROM sessions_terrain st
JOIN sites_mesure s USING (site_id)
CROSS JOIN generate_series(0, 700, 30) AS n
WHERE s.nom_site = 'Génie Militaire Nyalla';

-- Source de combustion
INSERT INTO sources_combustion (site_id, type_dechet, superficie_m2,
  frequence_brulage, saison, actif, observations)
SELECT site_id, 'mixte', 250.0, 'quotidien', 'toutes', TRUE,
  'Combustion de déchets plastiques, organiques et textiles'
FROM sites_mesure WHERE nom_site = 'Génie Militaire Nyalla';