# =============================================================================
# test-schema_tools.R -- the schema tools: introspection, the drift test and the
# migration generator (design note, decisions 20, 36, 42, 45).
#
# Each test builds scratch databases from the snapshot (core_schema.sql then
# calib_schema.sql) with psql, damages one a known way, and checks what the tools
# report and what the generated script does. Skipped without PostgreSQL.
# =============================================================================

test_that("the structure fingerprint follows names, columns and keys, not the text of a check expression", {
  skip_if_no_pg()
  pr <- new_pair()
  f0 <- schema_fingerprint(pr$pc)
  expect_identical(f0, schema_fingerprint(pr$tc))
  # a change inside a check expression leaves the fingerprint alone (that text differs between server
  # versions) and is found by the drift test
  pg_psql(pr$p, sql = paste(
    "ALTER TABLE madi_results.calib_fit DROP CONSTRAINT calib_fit_method_check;",
    "ALTER TABLE madi_results.calib_fit ADD CONSTRAINT calib_fit_method_check CHECK (method = ANY (ARRAY['frequentist'::text, 'bayesian'::text, 'other'::text]));"))
  expect_identical(f0, schema_fingerprint(pr$pc))
  expect_true(any(schema_drift(pr$pc, pr$tc)$object == "madi_results.calib_fit.calib_fit_method_check"))
  # but a new column, a renamed constraint, a changed index and a dropped key each change it
  changes <- list(
    "ALTER TABLE madi_results.calib_fit ADD COLUMN extra_col integer;",
    "ALTER TABLE madi_results.calib_fit RENAME CONSTRAINT calib_fit_method_check TO calib_fit_method_chk2;",
    "DROP INDEX madi_results.idx_calib_fit_best; CREATE INDEX idx_calib_fit_best ON madi_results.calib_fit (curve_id);",
    "ALTER TABLE madi_lumi_users.project_users DROP CONSTRAINT project_users_project_id_fkey;")
  for (sql in changes) {
    q <- new_pair()
    expect_identical(schema_fingerprint(q$pc), f0, info = sql)
    pg_psql(q$p, sql = sql)
    expect_false(identical(schema_fingerprint(q$pc), f0), info = sql)
  }
})

test_that("a database built from the snapshot has no drift, and the load is repeatable", {
  skip_if_no_pg()
  pr <- new_pair()
  expect_equal(nrow(schema_drift(pr$pc, pr$tc)), 0L)
  expect_identical(schema_fingerprint(pr$pc), schema_fingerprint(pr$tc))
  # a second load changes nothing
  pg_load(pr$p, pg_snapshot_files())
  expect_equal(nrow(schema_drift(pr$pc, pr$tc)), 0L)
  s <- schema_introspect(pr$pc)
  expect_gt(nrow(s$tables), 30); expect_gt(nrow(s$sequences), 5)
  expect_equal(nrow(s$triggers), 2L); expect_equal(nrow(s$functions), 6L)
})

test_that("the drift test reports each kind of difference (and so can fail)", {
  skip_if_no_pg()
  pr <- new_pair()
  r <- pg_psql(pr$p, sql = paste(
    "ALTER TABLE madi_results.calib_fit ALTER COLUMN is_best DROP DEFAULT;",
    "DROP INDEX madi_results.idx_calib_fit_best;",
    "ALTER TABLE madi_results.calib_samples DROP CONSTRAINT calib_samples_pcov_gate_class_chk;",
    "ALTER TABLE madi_results.calib_samples ALTER COLUMN agroup TYPE varchar(40);",
    "DROP TRIGGER trg_curve_lookup_set_multiplate_group_id ON madi_results.curve_lookup;",
    "DROP VIEW madi_results.calib_controls_qc;",
    "ALTER TABLE madi_results.calib_loo DROP COLUMN elpd_loo;",
    "CREATE TABLE madi_results.stray_table (x int);"))
  expect_equal(r$status, 0L, info = r$out)
  d <- schema_drift(pr$pc, pr$tc)
  has <- function(kind, status, pat) any(d$kind == kind & d$status == status & grepl(pat, d$object, fixed = TRUE))
  expect_true(has("table", "extra", "stray_table"))
  expect_true(has("column", "missing", "calib_loo.elpd_loo"))
  expect_true(has("column", "different", "calib_fit.is_best"))
  expect_true(has("column", "different", "calib_samples.agroup"))
  expect_true(has("constraint", "missing", "calib_samples_pcov_gate_class_chk"))
  expect_true(has("index", "missing", "idx_calib_fit_best"))
  expect_true(has("trigger", "missing", "trg_curve_lookup_set_multiplate_group_id"))
  expect_true(has("view", "missing", "calib_controls_qc"))
  expect_error(schema_drift(pr$pc, pr$tc, error = TRUE), "differs from the snapshot")
  expect_true(schema_fingerprint(pr$pc) != schema_fingerprint(pr$tc))
})

test_that("a missing function is reported", {
  skip_if_no_pg()
  pr <- new_pair()
  r <- pg_psql(pr$p, sql = paste(
    "DROP FUNCTION madi_results.resolve_settings_batch(bigint[]);"))
  expect_equal(r$status, 0L, info = r$out)
  d <- schema_drift(pr$pc, pr$tc)
  expect_true(any(d$kind == "function" & d$status == "missing" & grepl("resolve_settings_batch", d$object, fixed = TRUE)))
})

test_that("the generated script brings the database to the snapshot and a second generation is empty", {
  skip_if_no_pg()
  pr <- new_pair()
  # remove one object of each executable kind
  r <- pg_psql(pr$p, sql = paste(
    "ALTER TABLE madi_results.calib_fit ALTER COLUMN is_best DROP DEFAULT;",
    "DROP INDEX madi_results.idx_calib_fit_best;",
    "ALTER TABLE madi_results.calib_samples DROP CONSTRAINT calib_samples_pcov_gate_class_chk;",
    "DROP TRIGGER trg_curve_lookup_set_multiplate_group_id ON madi_results.curve_lookup;",
    "DROP TRIGGER after_project_insert ON madi_lumi_users.projects;",
    "ALTER TABLE madi_lumi_users.project_users DROP CONSTRAINT project_users_project_id_fkey;",
    "ALTER TABLE madi_lumi_users.project_access_keys DROP CONSTRAINT project_access_keys_project_id_key;",
    "ALTER TABLE madi_results.calib_loo DROP COLUMN elpd_loo;",
    "DROP TABLE madi_results.calib_controls CASCADE;",
    "DROP FUNCTION madi_results.resolve_settings_batch(bigint[]);",
    "ALTER TABLE madi_results.calib_settings ALTER COLUMN calib_settings_id DROP DEFAULT;",
    "DROP SEQUENCE madi_results.calib_settings_calib_settings_id_seq;"))
  expect_equal(r$status, 0L, info = r$out)
  sc <- write_script(pr)
  expect_gt(attr(sc$m, "n_executable"), 8L)
  expect_equal(attr(sc$m, "n_review"), 0L)
  expect_match(as.character(sc$m), "BEGIN;", fixed = TRUE)
  expect_match(as.character(sc$m), "Nothing in this script drops", fixed = TRUE)
  a <- pg_psql(pr$p, file = sc$file)
  expect_equal(a$status, 0L, info = a$out)
  expect_equal(nrow(schema_drift(pr$pc, pr$tc)), 0L)
  m2 <- schema_migration_sql(pr$pc, pr$tc)
  expect_equal(attr(m2, "n_executable"), 0L); expect_equal(attr(m2, "n_review"), 0L)
  expect_match(as.character(m2), "No changes", fixed = TRUE)
})

test_that("a sequence keeps its value, a restored trigger fires, a restored constraint rejects", {
  skip_if_no_pg()
  pr <- new_pair()
  ok <- pg_psql(pr$p, sql = "INSERT INTO madi_lumi_users.projects (project_name) VALUES ('a'), ('b'), ('c');")
  expect_equal(ok$status, 0L, info = ok$out)
  before <- DBI::dbGetQuery(pr$pc, "SELECT last_value FROM madi_lumi_users.projects_project_id_seq")[[1]]
  pg_psql(pr$p, sql = paste(
    "DROP TRIGGER after_project_insert ON madi_lumi_users.projects;",
    "ALTER TABLE madi_lumi_users.project_users DROP CONSTRAINT project_users_project_id_fkey;"))
  sc <- write_script(pr)
  expect_equal(pg_psql(pr$p, file = sc$file)$status, 0L)
  after <- DBI::dbGetQuery(pr$pc, "SELECT last_value FROM madi_lumi_users.projects_project_id_seq")[[1]]
  expect_equal(as.numeric(after), as.numeric(before))   # never reset or lowered
  # the trigger fires again: a new project gets an access key
  expect_equal(pg_psql(pr$p, sql = "INSERT INTO madi_lumi_users.projects (project_name) VALUES ('d');")$status, 0L)
  n <- DBI::dbGetQuery(pr$pc, "SELECT count(*) FROM madi_lumi_users.project_access_keys k JOIN madi_lumi_users.projects p USING (project_id) WHERE p.project_name = 'd'")[[1]]
  expect_equal(as.numeric(n), 1)
  # the foreign key is back: an orphan row is refused
  bad <- pg_psql(pr$p, sql = "INSERT INTO madi_lumi_users.project_users (project_id, user_id) VALUES (99999, 'u');")
  expect_true(bad$status != 0L); expect_match(bad$out, "foreign key|violates", ignore.case = TRUE)
})

test_that("a constraint that existing rows violate stops the whole script with a clear message", {
  skip_if_no_pg()
  pr <- new_pair()
  pg_psql(pr$p, sql = "INSERT INTO madi_lumi_users.projects (project_name) VALUES ('a');")
  r <- pg_psql(pr$p, sql = paste(
    "ALTER TABLE madi_lumi_users.project_users DROP CONSTRAINT project_users_project_id_fkey;",
    "INSERT INTO madi_lumi_users.project_users (project_id, user_id) VALUES (99999, 'orphan');",
    "ALTER TABLE madi_results.calib_fit ALTER COLUMN is_best DROP DEFAULT;"))
  expect_equal(r$status, 0L, info = r$out)
  sc <- write_script(pr)
  a <- pg_psql(pr$p, file = sc$file)
  expect_true(a$status != 0L)
  expect_match(a$out, "have no matching row", fixed = TRUE)
  # nothing was applied: the default is still missing
  d <- schema_drift(pr$pc, pr$tc)
  expect_true(any(d$kind == "column" & grepl("calib_fit.is_best", d$object, fixed = TRUE)))
  # unique violation too
  pr2 <- new_pair()
  pg_psql(pr2$p, sql = paste(
    "INSERT INTO madi_lumi_users.projects (project_name) VALUES ('a');",
    "ALTER TABLE madi_lumi_users.project_access_keys DROP CONSTRAINT project_access_keys_project_id_key;",
    "INSERT INTO madi_lumi_users.project_access_keys (project_id) SELECT project_id FROM madi_lumi_users.projects;"))
  sc2 <- write_script(pr2)
  a2 <- pg_psql(pr2$p, file = sc2$file)
  expect_true(a2$status != 0L); expect_match(a2$out, "not unique", fixed = TRUE)
})

test_that("changes that need a decision are REVIEW blocks, commented out; extras are never dropped", {
  skip_if_no_pg()
  pr <- new_pair()
  r <- pg_psql(pr$p, sql = paste(
    "ALTER TABLE madi_results.calib_samples ALTER COLUMN agroup TYPE varchar(40);",
    "CREATE TABLE madi_results.stray_table (x int);",
    "ALTER TABLE madi_results.calib_fit ADD COLUMN stray_col int;"))
  expect_equal(r$status, 0L, info = r$out)
  sc <- write_script(pr)
  rv <- attr(sc$m, "review")
  expect_true(any(rv$what == "column type" & grepl("calib_samples.agroup", rv$label, fixed = TRUE)))
  expect_true(any(rv$what == "extra" & grepl("stray_table", rv$label, fixed = TRUE)))
  expect_true(any(rv$what == "extra" & grepl("stray_col", rv$label, fixed = TRUE)))
  txt <- strsplit(as.character(sc$m), "\n")[[1]]
  alter_agroup <- grep("ALTER COLUMN \"agroup\" TYPE", txt, fixed = TRUE)
  expect_length(alter_agroup, 1L); expect_true(startsWith(txt[alter_agroup], "-- "))   # commented out
  expect_equal(attr(sc$m, "n_executable"), 0L)
  a <- pg_psql(pr$p, file = sc$file)
  expect_equal(a$status, 0L, info = a$out)
  tables <- DBI::dbGetQuery(pr$pc, "SELECT count(*) FROM pg_tables WHERE tablename = 'stray_table'")[[1]]
  expect_equal(as.numeric(tables), 1)                  # the extra table is still there
  w <- DBI::dbGetQuery(pr$pc, "SELECT character_maximum_length FROM information_schema.columns WHERE table_name = 'calib_samples' AND column_name = 'agroup'")[[1]]
  expect_equal(as.integer(w), 40L)
})

test_that("a script made for one database refuses to run on another", {
  skip_if_no_pg()
  pr <- new_pair()
  pg_psql(pr$p, sql = "ALTER TABLE madi_results.calib_fit ALTER COLUMN is_best DROP DEFAULT;")
  sc <- write_script(pr)
  other <- pg_snapshot_db("other")
  pg_psql(other, sql = paste("ALTER TABLE madi_results.calib_fit ALTER COLUMN is_best DROP DEFAULT;",
                             "DROP INDEX madi_results.idx_calib_fit_best;"))
  a <- pg_psql(other, file = sc$file)
  expect_true(a$status != 0L); expect_match(a$out, "structure fingerprint", fixed = TRUE)
})

test_that("the tables added in 0.9.0 and reshaped in 0.10.0 exist and enforce their keys and checks", {
  skip_if_no_pg()
  db <- pg_snapshot_db("new10"); con <- pg_con(db)
  tbl <- DBI::dbGetQuery(con, "SELECT tablename FROM pg_tables WHERE schemaname = 'madi_results'")$tablename
  new10 <- c("calib_diag_run", "calib_diag_curve", "calib_diag_group", "calib_diag_pattern",
             "calib_diag_finding", "calib_diag_action", "calib_diag_rules", "calib_diag_card", "calib_diag_topic",
             "schema_migrations", "calib_schema_help")
  expect_true(all(new10 %in% tbl))
  run <- function(sql) pg_psql(db, sql = sql)
  CURVE_SETUP <- paste("INSERT INTO madi_results.curve_lookup",
    "(curve_id, project_id, study_accession, experiment_accession, plateid, plate, nominal_sample_dilution)",
    "OVERRIDING SYSTEM VALUE VALUES (9001, 1, 'S', 'E', 'P1', 'P1', '1');")
  ok <- run(paste(
    "INSERT INTO madi_results.calib_diag_run (project_id, study_accession, experiment_accession, is_current, status, input_hash, rule_version)",
    "VALUES (1, 'S', 'E', true, 'ok', 'h1', 'r1');",
    CURVE_SETUP,
    "INSERT INTO madi_results.calib_diag_curve (run_id, curve_id, method) VALUES (1, 9001, 'frequentist');",
    "INSERT INTO madi_results.calib_diag_pattern (run_id, curve_id, method, pattern, basis, level) VALUES (1, 9001, 'frequentist', 'P1', 'fit group', 'clear');",
    "INSERT INTO madi_results.calib_diag_finding (run_id, curve_id, method, finding, basis, severity) VALUES (1, 9001, 'frequentist', 'f1', 'experiment', 'info');",
    "INSERT INTO madi_results.calib_diag_action (run_id, curve_id, method, priority, action, basis) VALUES (1, 9001, 'frequentist', 1, 'a1', 'experiment');",
    "INSERT INTO madi_results.calib_diag_rules (rule_version) VALUES ('r1');",
    "INSERT INTO madi_results.calib_diag_card (rule_version, card_id, card_end) VALUES ('r1', 'P1', 'upper');",
    "INSERT INTO madi_results.calib_diag_topic (rule_version, topic_id) VALUES ('r1', 'patterns.P1');",
    "INSERT INTO madi_results.calib_schema_help (contract_version, schema_version, table_name, column_name) VALUES ('0.15.0', '0.9.0', 't', NULL);"))
  expect_equal(ok$status, 0L, info = ok$out)
  refuse <- function(sql, pat) { r <- run(sql); expect_true(r$status != 0L, info = sql); expect_match(r$out, pat, ignore.case = TRUE, info = sql) }
  # one current run per experiment
  refuse("INSERT INTO madi_results.calib_diag_run (project_id, study_accession, experiment_accession, is_current, status, input_hash, rule_version) VALUES (1, 'S', 'E', true, 'ok', 'h2', 'r1');", "duplicate key|unique")
  expect_equal(run("INSERT INTO madi_results.calib_diag_run (project_id, study_accession, experiment_accession, is_current, status, input_hash, rule_version) VALUES (1, 'S', 'E', false, 'failed', 'h2', 'r1');")$status, 0L)
  refuse("INSERT INTO madi_results.calib_diag_run (project_id, study_accession, experiment_accession, status, input_hash, rule_version) VALUES (1, 'S', 'E', 'bad', 'h', 'r1');", "check")
  # the grain is (run_id, curve_id, method, pattern); a curve must exist in curve_lookup and in the run's curve rows
  refuse("INSERT INTO madi_results.calib_diag_pattern (run_id, curve_id, method, pattern, basis) VALUES (1, 9001, 'frequentist', 'P1', 'curve');", "duplicate key|unique")
  refuse("INSERT INTO madi_results.calib_diag_pattern (run_id, curve_id, method, pattern, basis) VALUES (1, 9001, 'bayesian', 'P2', 'curve');", "foreign key|violates")
  refuse("INSERT INTO madi_results.calib_diag_curve (run_id, curve_id, method) VALUES (1, 424242, 'frequentist');", "foreign key|violates")
  refuse("INSERT INTO madi_results.calib_diag_curve (run_id, curve_id, method) VALUES (1, 9001, 'other');", "check")
  refuse("INSERT INTO madi_results.calib_diag_pattern (run_id, curve_id, method, pattern, basis) VALUES (1, 9001, 'frequentist', 'P3', 'experiment');", "check")
  refuse("INSERT INTO madi_results.calib_diag_pattern (run_id, curve_id, method, pattern, basis) VALUES (1, NULL, 'frequentist', 'P3', 'curve');", "null")
  refuse("INSERT INTO madi_results.calib_diag_card (rule_version, card_id, card_end) VALUES ('r1', 'P2', 'middle');", "check")
  refuse("INSERT INTO madi_results.calib_diag_card (rule_version, card_id, card_end) VALUES ('nope', 'P2', 'upper');", "foreign key|violates")
  refuse("INSERT INTO madi_results.calib_schema_help (contract_version, schema_version, table_name, column_name) VALUES ('0.15.0', '0.9.0', 't', NULL);", "duplicate key|unique")
  refuse("INSERT INTO madi_results.schema_migrations (kind, schema_version) VALUES ('other', '0.9.0');", "check")
  # the group table (0.11.0): keyed by run, multiplate group and method; no curve_id, no foreign key to curve_lookup
  G1 <- "00000000-0000-0000-0000-000000000001"
  expect_equal(run(sprintf("INSERT INTO madi_results.calib_diag_group (run_id, multiplate_group_id, method, fit_job_id, n_curves, group_json) VALUES (1, '%s', 'frequentist', 'J1', 2, '{}');", G1))$status, 0L)
  expect_equal(run(sprintf("INSERT INTO madi_results.calib_diag_group (run_id, multiplate_group_id, method, fit_job_id) VALUES (1, '%s', 'frequentist', 'J2');", G1))$status, 0L)   # a second job of the same group is its own row
  refuse(sprintf("INSERT INTO madi_results.calib_diag_group (run_id, multiplate_group_id, method, fit_job_id) VALUES (1, '%s', 'frequentist', 'J1');", G1), "duplicate key|unique")
  expect_equal(run(sprintf("INSERT INTO madi_results.calib_diag_group (run_id, multiplate_group_id, method, fit_job_id) VALUES (1, '%s', 'bayesian', 'J1');", G1))$status, 0L)   # the other method is its own row
  refuse(sprintf("INSERT INTO madi_results.calib_diag_group (run_id, multiplate_group_id, method, fit_job_id) VALUES (1, '%s', 'other', 'J1');", G1), "check")
  refuse(sprintf("INSERT INTO madi_results.calib_diag_group (run_id, multiplate_group_id, method, fit_job_id) VALUES (99, '%s', 'frequentist', 'J1');", G1), "foreign key|violates")
  # deleting a run removes its children
  expect_equal(run("DELETE FROM madi_results.calib_diag_run WHERE run_id = 1;")$status, 0L)
  n <- DBI::dbGetQuery(con, paste("SELECT (SELECT count(*) FROM madi_results.calib_diag_curve) +",
                                  "(SELECT count(*) FROM madi_results.calib_diag_pattern) +",
                                  "(SELECT count(*) FROM madi_results.calib_diag_finding) +",
                                  "(SELECT count(*) FROM madi_results.calib_diag_group) +",
                                  "(SELECT count(*) FROM madi_results.calib_diag_action) AS n"))$n
  expect_equal(as.numeric(n), 0)
  # the load wrote its ledger row, and a second load does not add another
  pg_load(db, pg_snapshot_files())
  led <- DBI::dbGetQuery(con, "SELECT kind, schema_version FROM madi_results.schema_migrations")
  expect_equal(nrow(led), 1L); expect_equal(led$kind, "snapshot"); expect_equal(led$schema_version, calib_schema_version())
})

test_that("an applied generated script records itself and the schema version in force", {
  skip_if_no_pg()
  pr <- new_pair()
  pg_psql(pr$p, sql = "ALTER TABLE madi_results.calib_fit ALTER COLUMN is_best DROP DEFAULT;")
  sc <- write_script(pr)
  expect_match(as.character(sc$m), "INSERT INTO \"madi_results\".\"schema_migrations\"", fixed = TRUE)
  expect_equal(pg_psql(pr$p, file = sc$file)$status, 0L)
  g <- DBI::dbGetQuery(pr$pc, "SELECT schema_version, curvercore_version, source_fingerprint, review_pending FROM madi_results.schema_migrations WHERE kind = 'generated'")
  expect_equal(nrow(g), 1L)
  expect_equal(g$schema_version, calib_schema_version())
  expect_equal(g$review_pending, 0L)
  # a clean database gets no script and so no ledger row
  expect_equal(attr(schema_migration_sql(pr$pc, pr$tc), "n_executable"), 0L)
})

test_that("a view whose logic changed is found, and restored by the script", {
  skip_if_no_pg()
  pr <- new_pair()
  # same columns, different rows: only the text of the definition differs
  r <- pg_psql(pr$p, sql = paste(
    "CREATE OR REPLACE VIEW madi_results.curve_lookup_unmasked AS",
    "SELECT curve_id, multiplate_group_id, project_id, study_accession, experiment_accession, plateid,",
    "plate, nominal_sample_dilution, feature, antigen, source, wavelength, created_at",
    "FROM madi_results.curve_lookup WHERE project_id > 1;"))
  skip_if(r$status != 0L, paste("could not alter the view in this scratch database:", r$out))
  d <- schema_drift(pr$pc, pr$tc)
  expect_true(any(d$kind == "view" & d$status == "different" & grepl("curve_lookup_unmasked", d$object, fixed = TRUE)))
  sc <- write_script(pr)
  expect_gt(attr(sc$m, "n_executable"), 0L)
  expect_equal(pg_psql(pr$p, file = sc$file)$status, 0L)
  expect_equal(nrow(schema_drift(pr$pc, pr$tc)), 0L)
})

test_that("a constraint or index under another name is reported as a rename and not added again", {
  skip_if_no_pg()
  pr <- new_pair()
  r <- pg_psql(pr$p, sql = paste(
    "ALTER TABLE madi_results.calib_samples RENAME CONSTRAINT calib_samples_censor_type_chk TO calib_samples_censor_type_check;",
    "ALTER INDEX madi_results.idx_calib_fit_best RENAME TO idx_calib_fit_best_old;"))
  expect_equal(r$status, 0L, info = r$out)
  d <- schema_drift(pr$pc, pr$tc)
  expect_equal(sum(d$status == "renamed"), 2L)
  expect_false(any(d$status %in% c("missing", "extra")))
  expect_true(any(d$kind == "constraint" & grepl("censor_type_check -> calib_samples_censor_type_chk", d$object, fixed = TRUE)))
  expect_true(any(d$kind == "index" & grepl("idx_calib_fit_best_old -> idx_calib_fit_best", d$object, fixed = TRUE)))
  sc <- write_script(pr)
  expect_equal(attr(sc$m, "n_executable"), 0L)
  rv <- attr(sc$m, "review")
  expect_equal(sum(rv$what == "rename"), 2L); expect_equal(sum(rv$what == "extra"), 0L)
  txt <- strsplit(as.character(sc$m), "\n")[[1]]
  ren <- grep("RENAME", txt, fixed = TRUE)
  expect_length(ren, 2L); expect_true(all(startsWith(txt[ren], "-- ")))      # commented out, a person decides
  # nothing was added as a second copy, and applying the script changes nothing
  expect_equal(pg_psql(pr$p, file = sc$file)$status, 0L)
  n <- DBI::dbGetQuery(pr$pc, "SELECT count(*) FROM pg_constraint WHERE conname LIKE 'calib_samples_censor_type%'")[[1]]
  expect_equal(as.numeric(n), 1)
  # once the renames are applied by hand, the database matches the snapshot
  pg_psql(pr$p, sql = paste(
    "ALTER TABLE madi_results.calib_samples RENAME CONSTRAINT calib_samples_censor_type_check TO calib_samples_censor_type_chk;",
    "ALTER INDEX madi_results.idx_calib_fit_best_old RENAME TO idx_calib_fit_best;"))
  expect_equal(nrow(schema_drift(pr$pc, pr$tc)), 0L)
})

test_that("the listed difference (project_id > 0 against >= 16) is allowed and named, not changed", {
  skip_if_no_pg()
  pr <- new_pair()
  r <- pg_psql(pr$p, sql = paste(
    "ALTER TABLE madi_results.curve_lookup DROP CONSTRAINT curve_lookup_real_project_chk;",
    "ALTER TABLE madi_results.curve_lookup ADD CONSTRAINT curve_lookup_real_project_chk CHECK (project_id >= 16);"))
  expect_equal(r$status, 0L, info = r$out)
  d <- schema_drift(pr$pc, pr$tc)
  expect_equal(nrow(d), 0L)
  expect_equal(nrow(attr(d, "allowed")), 1L)
  expect_equal(nrow(schema_drift(pr$pc, pr$tc, allowed = NULL)), 1L)   # without the list it is a difference
  sc <- write_script(pr)
  expect_match(as.character(sc$m), "Allowed (listed) differences", fixed = TRUE)
  expect_equal(attr(sc$m, "n_executable"), 0L)
})

test_that("a database at the previous release (v0.14.2) reaches the snapshot through the generated script", {
  skip_if_no_pg()
  skip_if_not(nzchar(Sys.which("git")), "git not available")
  root <- testthat::test_path("..", "..")
  old <- tryCatch(suppressWarnings(system2("git", c("-C", root, "show", "v0.14.2:R/calib_schema.sql"),
                                           stdout = TRUE, stderr = FALSE)),
                  error = function(e) NULL)
  skip_if(is.null(old) || length(old) < 50 || !is.null(attr(old, "status")), "tag v0.14.2 not available")
  oldf <- withr::local_tempfile(fileext = ".sql"); writeLines(old, oldf)
  tdb <- pg_snapshot_db("tgt"); p <- pg_new_db("prev")
  pg_load(p, c(pg_snapshot_files()[1], oldf))      # core as now, calib as released in 0.14.2
  tc <- pg_con(tdb); pc <- pg_con(p)
  f <- withr::local_tempfile(fileext = ".sql")
  m <- schema_migration_sql(pc, tc, file = f, snapshot_files = pg_snapshot_files())
  expect_gt(attr(m, "n_executable"), 0L)
  a <- pg_psql(p, file = f)
  expect_equal(a$status, 0L, info = a$out)
  d <- schema_drift(pc, tc)
  # what is left is exactly what needs a decision: the column width, and the four checks that
  # the released 0.14.2 file left unnamed (production, and now the snapshot, call them *_chk)
  expect_true(all((d$kind == "column" & grepl("agroup", d$object, fixed = TRUE)) | d$status == "renamed"))
  expect_equal(sum(d$status == "renamed"), 4L)
  expect_equal(attr(schema_migration_sql(pc, tc), "n_executable"), 0L)
})
