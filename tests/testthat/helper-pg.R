# =============================================================================
# helper-pg.R -- PostgreSQL helpers for the schema tests.
#
# The tests need a PostgreSQL server (a CI service container, or a local one) and
# the psql client. They are SKIPPED, not failed, when none is found, so
# devtools::test() passes on a machine without PostgreSQL. Connection settings
# come from the standard libpq variables (PGHOST, PGPORT, PGUSER, PGPASSWORD);
# PSQL may name the psql executable. Every write to a database goes through
# psql (design note, decision 36); R only reads.
# =============================================================================

pg_psql_path <- function() {
  p <- Sys.getenv("PSQL")
  if (nzchar(p)) p else unname(Sys.which("psql"))
}

pg_available <- function() {
  nzchar(Sys.getenv("PGHOST")) && nzchar(pg_psql_path()) &&
    requireNamespace("DBI", quietly = TRUE) && requireNamespace("RPostgres", quietly = TRUE) &&
    requireNamespace("withr", quietly = TRUE)
}

skip_if_no_pg <- function() {
  testthat::skip_if_not(pg_available(),
    "no PostgreSQL: set PGHOST (and PGPORT, PGUSER), install psql, DBI, RPostgres and withr")
}

pg_sql_dir <- function() {
  d <- system.file("sql", package = "curveRcore")
  if (!nzchar(d)) d <- testthat::test_path("..", "..", "inst", "sql")
  d
}

pg_snapshot_files <- function() {
  d <- pg_sql_dir()
  c(file.path(d, "core_schema.sql"), file.path(d, "calib_schema.sql"))
}

# Run psql against a database; returns list(status, out). Stops at the first error.
pg_psql <- function(db, file = NULL, sql = NULL) {
  if (is.null(file)) {   # statements go through a file, so no shell quoting is involved
    file <- tempfile(fileext = ".sql"); on.exit(unlink(file), add = TRUE)
    writeLines(sql, file)
  }
  args <- c("-v", "ON_ERROR_STOP=1", "-q", "-X", "-d", db, "-f", shQuote(file))
  out <- suppressWarnings(system2(pg_psql_path(), args, stdout = TRUE, stderr = TRUE))
  st <- attr(out, "status"); if (is.null(st)) st <- 0L
  list(status = st, out = paste(out, collapse = "\n"))
}

pg_new_db <- function(label, envir = parent.frame()) {
  name <- tolower(paste0("cc_", label, "_", Sys.getpid(), "_", sample.int(1e6, 1)))
  r <- pg_psql("postgres", sql = paste0("CREATE DATABASE ", name))
  if (r$status != 0) stop("could not create a scratch database: ", r$out)
  withr::defer(pg_psql("postgres", sql = paste0("DROP DATABASE IF EXISTS ", name, " WITH (FORCE)")), envir = envir)
  name
}

pg_load <- function(db, files) {
  for (f in files) {
    r <- pg_psql(db, file = f)
    if (r$status != 0) stop("loading ", basename(f), " failed: ", r$out)
  }
  invisible(db)
}

pg_snapshot_db <- function(label, envir = parent.frame()) {
  db <- pg_new_db(label, envir = envir)
  pg_load(db, pg_snapshot_files())
  db
}

pg_con <- function(db, envir = parent.frame()) {
  con <- DBI::dbConnect(RPostgres::Postgres(), dbname = db)
  withr::defer(try(DBI::dbDisconnect(con), silent = TRUE), envir = envir)
  con
}

# A pair of scratch databases loaded from the snapshot: `p` (to be damaged) and `t` (the target).
new_pair <- function(envir = parent.frame()) {
  p <- pg_snapshot_db("src", envir = envir); t <- pg_snapshot_db("tgt", envir = envir)
  list(p = p, t = t, pc = pg_con(p, envir = envir), tc = pg_con(t, envir = envir))
}
write_script <- function(pair, envir = parent.frame()) {
  f <- withr::local_tempfile(fileext = ".sql", .local_envir = envir)
  m <- schema_migration_sql(pair$pc, pair$tc, file = f, snapshot_files = pg_snapshot_files())
  list(file = f, m = m)
}
