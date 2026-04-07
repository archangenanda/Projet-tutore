library(plumber)
library(DBI)
library(RPostgres)
library(dplyr)

# -- Connexion PostgreSQL ----------------------------------
get_con <- function() {
  dbConnect(
    RPostgres::Postgres(),
    host     = "localhost",
    port     = 5432,
    dbname   = "cov_douala",
    user     = "postgres",
    password = Sys.getenv("DB_PASSWORD")
  )
}

#* @apiTitle API DoualaAirWatch
#* @apiDescription COV & Formaldéhyde — Combustion informelle Douala

# -- CORS -------------------------------------------------
#* @filter cors
function(req, res) {
  res$setHeader("Access-Control-Allow-Origin",  "*")
  res$setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
  res$setHeader("Access-Control-Allow-Headers", "Content-Type")
  if (req$REQUEST_METHOD == "OPTIONS") {
    res$status <- 200
    return(list())
  }
  plumber::forward()
}

# =========================================================
#  SYSTÈME
# =========================================================

#* @tag Système
#* @get /ping
function() {
  list(
    status  = "ok",
    message = "API DoualaAirWatch opérationnelle",
    version = "1.0.0"
  )
}

# =========================================================
#  SITES
# =========================================================

#* @tag Sites
#* @get /sites
function() {
  con <- get_con()
  on.exit(dbDisconnect(con))
  dbGetQuery(con,
    "SELECT site_id, nom_site, arrondissement,
            latitude, longitude, type_zone, description
     FROM sites_mesure
     ORDER BY arrondissement")
}

#* @tag Sites
#* @param site_id UUID du site
#* @get /sites/<site_id>
function(site_id) {
  con <- get_con()
  on.exit(dbDisconnect(con))
  dbGetQuery(con,
    "SELECT s.*,
            COUNT(DISTINCT st.session_id) AS nb_sessions,
            COUNT(DISTINCT m.mesure_id)   AS nb_mesures_cov,
            COUNT(DISTINCT h.hcho_id)     AS nb_mesures_hcho
     FROM sites_mesure s
     LEFT JOIN sessions_terrain st USING (site_id)
     LEFT JOIN mesures_cov m USING (session_id)
     LEFT JOIN mesures_formaldehyde h USING (session_id)
     WHERE s.site_id = $1
     GROUP BY s.site_id", list(site_id))
}

# =========================================================
#  COV
# =========================================================

#* @tag COV
#* @param site_id UUID du site (optionnel)
#* @get /cov/stats
function(site_id = NULL) {
  con <- get_con()
  on.exit(dbDisconnect(con))
  where  <- if (!is.null(site_id)) "WHERE s.site_id = $1" else ""
  params <- if (!is.null(site_id)) list(site_id) else list()
  dbGetQuery(con, sprintf(
    "SELECT s.nom_site, s.arrondissement,
            COUNT(*)                                AS n_mesures,
            ROUND(AVG(benzene_ugm3)::numeric, 3)   AS moy_benzene,
            ROUND(MAX(benzene_ugm3)::numeric, 3)   AS max_benzene,
            ROUND(AVG(toluene_ugm3)::numeric, 3)   AS moy_toluene,
            ROUND(AVG(total_cov_ugm3)::numeric, 3) AS moy_total_cov
     FROM mesures_cov m
     JOIN sessions_terrain st USING (session_id)
     JOIN sites_mesure s USING (site_id)
     %s
     GROUP BY s.site_id, s.nom_site, s.arrondissement
     ORDER BY moy_total_cov DESC", where), params)
}

#* @tag COV
#* @param site_id UUID du site
#* @get /cov/serie/<site_id>
function(site_id) {
  con <- get_con()
  on.exit(dbDisconnect(con))
  dbGetQuery(con,
    "SELECT m.date_heure, m.benzene_ugm3, m.toluene_ugm3,
            m.total_cov_ugm3, s.nom_site
     FROM mesures_cov m
     JOIN sessions_terrain st USING (session_id)
     JOIN sites_mesure s USING (site_id)
     WHERE s.site_id = $1
     ORDER BY m.date_heure", list(site_id))
}

# =========================================================
#  FORMALDÉHYDE
# =========================================================

#* @tag Formaldéhyde
#* @param site_id UUID du site (optionnel)
#* @get /hcho/stats
function(site_id = NULL) {
  con <- get_con()
  on.exit(dbDisconnect(con))
  where  <- if (!is.null(site_id)) "WHERE s.site_id = $1" else ""
  params <- if (!is.null(site_id)) list(site_id) else list()
  dbGetQuery(con, sprintf(
    "SELECT s.nom_site, s.arrondissement,
            COUNT(*)                              AS n_mesures,
            ROUND(AVG(hcho_ugm3)::numeric, 3)    AS moy_hcho,
            ROUND(MAX(hcho_ugm3)::numeric, 3)    AS max_hcho,
            ROUND(AVG(hcho_ppb)::numeric, 2)     AS moy_hcho_ppb,
            COUNT(*) FILTER (WHERE hcho_ugm3 > 6)  AS depassements_oms
     FROM mesures_formaldehyde m
     JOIN sessions_terrain st USING (session_id)
     JOIN sites_mesure s USING (site_id)
     %s
     GROUP BY s.site_id, s.nom_site, s.arrondissement
     ORDER BY moy_hcho DESC", where), params)
}

#* @tag Formaldéhyde
#* @param site_id UUID du site
#* @get /hcho/serie/<site_id>
function(site_id) {
  con <- get_con()
  on.exit(dbDisconnect(con))
  dbGetQuery(con,
    "SELECT h.date_heure, h.hcho_ugm3, h.hcho_ppb, s.nom_site
     FROM mesures_formaldehyde h
     JOIN sessions_terrain st USING (session_id)
     JOIN sites_mesure s USING (site_id)
     WHERE s.site_id = $1
     ORDER BY h.date_heure", list(site_id))
}

# =========================================================
#  TEMTOP LKC-1000S+ — Import CSV
# =========================================================

#* @tag Temtop
#* @get /temtop/mesures
function() {
  con <- get_con()
  on.exit(dbDisconnect(con))
  dbGetQuery(con,
    "SELECT t.date_heure, t.hcho_ugm3, t.tvoc_ugm3,
            t.pm25_ugm3, t.pm10_ugm3, t.aqi,
            t.temperature_c, t.humidite_pct,
            t.distance_source_m, t.statut_mesure,
            s.nom_site, s.arrondissement
     FROM mesures_temtop t
     JOIN sessions_terrain st USING (session_id)
     JOIN sites_mesure s USING (site_id)
     ORDER BY t.date_heure DESC
     LIMIT 100")
}

#* @tag Temtop
#* @param body Données CSV Temtop parsées
#* @post /temtop/import
#* @serializer json
function(req) {
  con <- get_con()
  on.exit(dbDisconnect(con))
  
  body <- jsonlite::fromJSON(req$postBody)
  
  tryCatch({
    # Enregistrer l'import
    dbExecute(con,
      "INSERT INTO imports_temtop 
       (session_id, nom_fichier, nb_lignes, statut)
       VALUES ($1, $2, $3, 'traité')",
      list(body$session_id, body$nom_fichier, body$nb_lignes))
    
    # Récupérer l'import_id
    import_id <- dbGetQuery(con,
      "SELECT import_id FROM imports_temtop 
       ORDER BY date_import DESC LIMIT 1")$import_id[1]
    
    # Insérer les mesures
    for (i in seq_len(nrow(body$mesures))) {
      m <- body$mesures[i, ]
      dbExecute(con,
        "INSERT INTO mesures_temtop
         (import_id, session_id, date_heure, hcho_ugm3, tvoc_ugm3,
          pm25_ugm3, pm10_ugm3, aqi, temperature_c, humidite_pct,
          distance_source_m, statut_mesure)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,'brute')",
        list(import_id, body$session_id, m$date_heure,
             m$hcho, m$tvoc, m$pm25, m$pm10, m$aqi,
             m$temperature, m$humidite, body$distance_source_m))
    }
    list(status = "ok", message = paste(nrow(body$mesures), "mesures importées"))
  }, error = function(e) {
    list(status = "erreur", message = e$message)
  })
}

# =========================================================
#  ALERTES
# =========================================================

#* @tag Alertes
#* @get /alertes
function() {
  con <- get_con()
  on.exit(dbDisconnect(con))
  dbGetQuery(con,
    "SELECT s.nom_site, s.arrondissement,
            'HCHO' AS polluant,
            ROUND(h.hcho_ugm3::numeric, 2) AS valeur,
            'µg/m³' AS unite,
            6.0 AS seuil_oms,
            ROUND((h.hcho_ugm3 / 6.0 * 100)::numeric, 1) AS pct_seuil,
            h.date_heure,
            CASE WHEN h.hcho_ugm3 > 12 THEN 'High'
                 WHEN h.hcho_ugm3 > 6  THEN 'Moderate'
                 ELSE 'Low' END AS niveau
     FROM mesures_formaldehyde h
     JOIN sessions_terrain st USING (session_id)
     JOIN sites_mesure s USING (site_id)
     WHERE h.hcho_ugm3 > 6
     UNION ALL
     SELECT s.nom_site, s.arrondissement,
            'Benzène' AS polluant,
            ROUND(m.benzene_ugm3::numeric, 2) AS valeur,
            'µg/m³' AS unite,
            1.7 AS seuil_oms,
            ROUND((m.benzene_ugm3 / 1.7 * 100)::numeric, 1) AS pct_seuil,
            m.date_heure,
            CASE WHEN m.benzene_ugm3 > 5  THEN 'High'
                 WHEN m.benzene_ugm3 > 1.7 THEN 'Moderate'
                 ELSE 'Low' END AS niveau
     FROM mesures_cov m
     JOIN sessions_terrain st USING (session_id)
     JOIN sites_mesure s USING (site_id)
     WHERE m.benzene_ugm3 > 1.7
     ORDER BY date_heure DESC
     LIMIT 20")
}

# =========================================================
#  DASHBOARD — Statistiques générales
# =========================================================

#* @tag Dashboard
#* @get /dashboard/stats
function() {
  con <- get_con()
  on.exit(dbDisconnect(con))
  
  sites     <- dbGetQuery(con, "SELECT COUNT(*) AS n FROM sites_mesure")$n
  mesures   <- dbGetQuery(con, "SELECT COUNT(*) AS n FROM mesures_temtop")$n
  moy_hcho  <- dbGetQuery(con, "SELECT ROUND(AVG(hcho_ugm3)::numeric,2) AS v FROM mesures_formaldehyde")$v
  moy_tvoc  <- dbGetQuery(con, "SELECT ROUND(AVG(tvoc_ugm3)::numeric,2) AS v FROM mesures_temtop")$v
  alertes   <- dbGetQuery(con,
    "SELECT COUNT(*) AS n FROM mesures_formaldehyde WHERE hcho_ugm3 > 6")$n
  
  list(
    sites_actifs   = sites,
    total_mesures  = mesures,
    moy_hcho_ugm3  = moy_hcho,
    moy_tvoc_ugm3  = moy_tvoc,
    nb_alertes     = alertes
  )
}