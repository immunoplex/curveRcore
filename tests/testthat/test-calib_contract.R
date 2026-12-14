# =============================================================================
# test-calib_contract.R -- the contract registry, the diagnostics validator and the
# checks that compare a database with the contract (design note, decisions 11, 20,
# 31 and 45). The tests that need a database are skipped without PostgreSQL.
# =============================================================================

test_that("the registry describes 15 tables with consistent columns and keys", {
  ctr <- calib_contract()
  expect_setequal(unique(ctr$table), c(
    "calib_weights", "calib_weights_fit", "calib_controls", "calib_standards", "control_reference",
    "calib_diag_run", "calib_diag_curve", "calib_diag_group", "calib_diag_pattern",
    "calib_diag_finding", "calib_diag_action", "calib_diag_rules", "calib_diag_card", "calib_diag_topic",
    "schema_migrations", "calib_schema_help"))
  expect_false(anyDuplicated(ctr[c("table", "column")]) > 0)
  expect_true(all(nzchar(ctr$type)) && all(nzchar(ctr$description)))
  expect_true(all(ctr$kind %in% c("result", "reference", "ledger", "help")))
  # every table has a key, numbered 1..n in order
  for (t in unique(ctr$table)) {
    k <- ctr$key_position[ctr$table == t & ctr$key]
    expect_true(length(k) >= 1, info = t)
    expect_identical(sort(k), seq_along(k), info = t)
    expect_true(all(is.na(ctr$key_position[ctr$table == t & !ctr$key])), info = t)
  }
  # a key column is never nullable
  expect_false(any(ctr$key & ctr$nullable))
  expect_equal(nrow(calib_contract("calib_diag_run")), 25L)
  expect_error(calib_contract("no_such_table"), "not a table of the data contract")
  tb <- calib_contract_tables()
  expect_equal(nrow(tb), 16L)
  expect_equal(sort(unique(tb$kind)), c("help", "ledger", "reference", "result"))
  expect_equal(tb$n_columns[tb$table == "calib_diag_card"], 10L)
  expect_equal(nrow(calib_contract_tables(kind = "reference")), 4L)
})

test_that("the older contract functions and the registry agree", {
  expect_equal(nrow(calib_contract("calib_weights")), nrow(weights_contract("sample")))
  expect_equal(nrow(calib_contract("calib_weights_fit")), nrow(weights_contract("fit")))
  expect_equal(nrow(calib_contract("calib_controls")), nrow(point_estimates_contract("controls")))
  expect_equal(nrow(calib_contract("calib_standards")), nrow(point_estimates_contract("standards")))
})

test_that("the snapshot text is available and both files are required", {
  sql <- calib_schema_sql("both")
  expect_true(any(grepl("CREATE TABLE IF NOT EXISTS madi_results.calib_diag_run", sql, fixed = TRUE)))
  expect_true(any(grepl("CREATE TABLE IF NOT EXISTS madi_results.curve_lookup", sql, fixed = TRUE)))
  # core comes before calib
  expect_lt(grep("CREATE TABLE IF NOT EXISTS madi_results.curve_lookup", sql, fixed = TRUE)[1],
            grep("CREATE TABLE IF NOT EXISTS madi_results.calib_fit ", sql, fixed = TRUE)[1])
  expect_false(any(grepl("CREATE TABLE IF NOT EXISTS madi_results.curve_lookup", calib_schema_sql("calib"), fixed = TRUE)))
})

good_run <- function() data.frame(project_id = 1L, study_accession = "S", experiment_accession = "E",
                                  status = "ok", input_hash = "h", rule_version = "r1", stringsAsFactors = FALSE)

test_that("validate_diag_table accepts good rows and refuses bad ones", {
  expect_invisible(validate_diag_table(good_run(), "run"))
  expect_error(validate_diag_table(transform(good_run(), extra = 1), "run"), "unknown column")
  expect_error(validate_diag_table(good_run()[, -1], "run"), "missing required column")
  r <- good_run(); r$input_hash <- NA
  expect_error(validate_diag_table(r, "run"), "missing values")
  r <- good_run(); r$status <- "maybe"
  expect_error(validate_diag_table(r, "run"), "not allowed")
  card <- data.frame(rule_version = "r1", card_id = c("P1", "P2"), card_end = c("upper", "middle"))
  expect_error(validate_diag_table(card, "card"), "not allowed")
  card$card_end <- "upper"
  expect_invisible(validate_diag_table(card, "card"))
  expect_error(validate_diag_table(rbind(card, card), "card"), "duplicate")
  # a pattern row is per curve and method: a repeat is a duplicate; a row without a curve is refused
  pat <- data.frame(run_id = 1, curve_id = 7, method = "frequentist", pattern = c("P1", "P1"), basis = "curve")
  expect_error(validate_diag_table(pat, "pattern"), "duplicate")
  pat$pattern <- c("P1", "P2")
  expect_invisible(validate_diag_table(pat, "pattern"))
  expect_error(validate_diag_table(transform(pat, curve_id = NA_real_), "pattern"), "missing values")
  expect_error(validate_diag_table(transform(pat, basis = "experiment"), "pattern"), "not allowed")
  expect_error(validate_diag_table(transform(pat, method = "other"), "pattern"), "not allowed")
  expect_error(validate_diag_table(pat[setdiff(names(pat), "curve_id")], "pattern"), "missing required")
  expect_invisible(validate_diag_table(data.frame(run_id = 1, curve_id = 7, method = "bayesian", finding = "f", basis = "experiment"), "finding"))
  expect_error(validate_diag_table(data.frame(run_id = 1, unit = "u", finding = "f"), "finding"), "unknown column")
})

test_that("the database matches the contract for every table, column, type and nullability", {
  skip_if_no_pg()
  db <- pg_snapshot_db("contract"); con <- pg_con(db)
  expect_equal(nrow(check_schema(con, error = FALSE)), 0L)
  # the contract describes every column of its tables, and no more
  s <- schema_introspect(con); ctr <- calib_contract()
  for (t in unique(ctr$table)) {
    expect_setequal(s$columns$col[s$columns$tbl == t], ctr$column[ctr$table == t])
  }
})

test_that("check_schema reports a missing table, a missing column and a wrong type or nullability", {
  skip_if_no_pg()
  db <- pg_snapshot_db("contract2"); con <- pg_con(db)
  r <- pg_psql(db, sql = paste(
    "ALTER TABLE madi_results.calib_diag_run DROP COLUMN seconds;",
    "ALTER TABLE madi_results.calib_diag_curve ALTER COLUMN basis_group_size TYPE bigint;",
    "ALTER TABLE madi_results.calib_diag_run ALTER COLUMN error SET NOT NULL;",
    "DROP TABLE madi_results.calib_diag_topic;"))
  expect_equal(r$status, 0L, info = r$out)
  p <- check_schema(con, error = FALSE)
  has <- function(tb, col, pat) any(p$table == tb & (p$column == col | (is.na(p$column) & is.na(col))) & grepl(pat, p$problem, fixed = TRUE))
  expect_true(has("calib_diag_run", "seconds", "column missing"))
  expect_true(has("calib_diag_curve", "basis_group_size", "type differs"))
  expect_true(has("calib_diag_run", "error", "nullability differs"))
  expect_true(has("calib_diag_topic", NA_character_, "table missing"))
  expect_error(check_schema(con), "does not match")
})

test_that("a dependent declares what it uses and is checked against the database", {
  skip_if_no_pg()
  db <- pg_snapshot_db("uses"); con <- pg_con(db)
  uses <- list(curve_lookup = c(curve_id = "bigint", project_id = "integer", multiplate_group_id = "uuid"),
               calib_diag_run = c("run_id", "status", "input_hash"),
               "madi_results.calib_fit" = c("curve_id", "is_best"))
  expect_equal(nrow(check_schema(con, uses, error = FALSE)), 0L)
  bad <- list(curve_lookup = c(curve_id = "text", no_such_column = "integer"), no_such_table = "x")
  p <- check_schema(con, bad, error = FALSE)
  expect_true(any(p$column == "curve_id" & grepl("type differs", p$problem, fixed = TRUE), na.rm = TRUE))
  expect_true(any(p$column == "no_such_column" & grepl("column missing", p$problem, fixed = TRUE), na.rm = TRUE))
  expect_true(any(p$table == "no_such_table" & grepl("table missing", p$problem, fixed = TRUE)))
})

test_that("schema_status reports the version, the ledger and the comparison with the snapshot", {
  skip_if_no_pg()
  pr <- new_pair()
  st <- schema_status(pr$pc, pr$tc)
  expect_equal(st$recorded_version, calib_schema_version())
  expect_true(st$compatible)
  expect_equal(nrow(st$ledger), 1L)
  expect_true(st$matches_snapshot)
  pg_psql(pr$p, sql = "ALTER TABLE madi_results.calib_fit ALTER COLUMN is_best DROP DEFAULT;")
  expect_false(schema_status(pr$pc, pr$tc)$matches_snapshot)
  # an older recorded version is not compatible
  pg_psql(pr$p, sql = "UPDATE madi_results.schema_version SET version = '0.7.0' WHERE component = 'calib_schema';")
  expect_false(schema_status(pr$pc)$compatible)
  expect_output(print(schema_status(pr$pc)), "Recorded calib schema version")
})
