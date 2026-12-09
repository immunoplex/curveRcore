# =============================================================================
# helper-sql.R -- where the tests find the schema snapshot.
#
# The snapshot ships with the package (inst/sql, installed as sql/), so the tests that
# read it work both from the source tree and from the installed package that
# R CMD check tests. In the source tree system.file() still finds it (devtools and
# pkgload map it to inst/), and the relative path is the fallback.
# =============================================================================

calib_schema_path <- function() {
  p <- system.file("sql", "calib_schema.sql", package = "curveRcore")
  if (!nzchar(p)) p <- testthat::test_path("..", "..", "inst", "sql", "calib_schema.sql")
  if (file.exists(p)) p else NA_character_
}
