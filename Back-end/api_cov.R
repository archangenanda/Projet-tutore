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

#* @apiTitle API COV & Formaldéhyde — Douala
#* @apiDescription Combustion informelle des déchets

# -- CORS pour React --------------------------------------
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

# -- Test de connexion ------------------------------------
#* @tag Système
#* @get /ping
function() {
  list(
    status  = "ok",
    message = "API DoualaAirWatch opérationnelle",
    version = "1.0.0"
  )
}

# -- Liste des sites --------------------------------------
#* @tag Sites
#* @get /sites
function() {
  con <- get_con()
  on.exit(dbDisconnect(con))
  dbGetQuery(con,
    "SELECT site_id, nom_site, arrondissement,
            type_zone, description
     FROM sites_mesure
     ORDER BY arrondissement")
}

# -- Statistiques COV par site ----------------------------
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
            COUNT(*)                              AS n_mesures,
            ROUND(AVG(benzene_ugm3)::numeric, 3)    AS moy_benzene,
            ROUND(MAX(benzene_ugm3)::numeric, 3)    AS max_benzene,
            ROUND(AVG(total_cov_ugm3)::numeric, 3) AS moy_total_cov
     FROM mesures_cov m
     JOIN sessions_terrain st USING (session_id)
     JOIN sites_mesure s USING (site_id)
     %s
     GROUP BY s.site_id, s.nom_site, s.arrondissement
     ORDER BY moy_total_cov DESC", where), params)
}

# -- Statistiques Formaldéhyde ----------------------------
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
            COUNT(*)                             AS n_mesures,
            ROUND(AVG(hcho_ugm3)::numeric, 3)   AS moy_hcho,
            ROUND(MAX(hcho_ugm3)::numeric, 3)   AS max_hcho,
            COUNT(*) FILTER (WHERE hcho_ugm3 > 6)   AS depassements_oms
     FROM mesures_formaldehyde m
     JOIN sessions_terrain st USING (session_id)
     JOIN sites_mesure s USING (site_id)
     %s
     GROUP BY s.site_id, s.nom_site, s.arrondissement
     ORDER BY moy_hcho DESC", where), params)
}