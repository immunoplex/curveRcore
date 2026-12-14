# =============================================================================
# test-grain_contract.R -- the basis rule: curve_id of curve_lookup is the basis of
# every per-fit result. These tests read the schema snapshot (no database needed) and
# fail when the declared grain (calib_grain()) and the snapshot disagree.
# Moving away from curve_id as the basis is a major act: edit R/grain_contract.R in a
# reviewed commit, add a "Contract change" section to NEWS.md, change the version,
# and change the pinned digest below in the same commit.
# =============================================================================

# the tables of the snapshot with their columns and foreign keys, read from the SQL text
snapshot_tables <- function() {
  f <- c(system.file("sql", "core_schema.sql", package = "curveRcore"),
         system.file("sql", "calib_schema.sql", package = "curveRcore"))
  if (!all(nzchar(f))) f <- testthat::test_path("..", "..", "inst", "sql", c("core_schema.sql", "calib_schema.sql"))
  l <- sub("\r$", "", unlist(lapply(f, readLines, warn = FALSE)))
  st <- grep("^CREATE TABLE IF NOT EXISTS [a-z_]+\\.[a-z_0-9]+ \\(", l)
  out <- lapply(st, function(i) {
    nm <- sub("^CREATE TABLE IF NOT EXISTS [a-z_]+\\.([a-z_0-9]+) \\(.*", "\\1", l[i])
    e <- i + which(l[(i + 1):length(l)] == ");")[1]
    b <- l[(i + 1):(e - 1)]
    col <- b[grepl("^    [a-z_0-9]+ ", b) & !grepl("^    (CONSTRAINT|PRIMARY|UNIQUE|CHECK|FOREIGN) ", b)]
    list(table = nm, columns = sub("^    ([a-z_0-9]+) .*", "\\1", col),
         fk = any(grepl("FOREIGN KEY \\(curve_id\\) REFERENCES [a-z_]+\\.curve_lookup\\(curve_id\\)", b)))
  })
  names(out) <- vapply(out, `[[`, "", "table")
  out
}

test_that("every table of the snapshot has a declared grain, and every declared table exists", {
  snap <- snapshot_tables(); g <- calib_grain()
  expect_false(anyDuplicated(g$table) > 0)
  expect_setequal(names(snap), g$table)
  expect_true(all(g$grain %in% c("basis", "curve", "curve_method", "group_method", "exempt")))
  expect_equal(sum(g$grain == "basis"), 1L)
  expect_identical(g$table[g$grain == "basis"], "curve_lookup")
  # an exemption always says why
  expect_true(all(nzchar(g$reason[g$grain %in% c("basis", "exempt")])))
})

test_that("a table declared per curve is keyed by curve_id (and method) and nothing with a curve_id is exempt", {
  snap <- snapshot_tables(); g <- calib_grain()
  for (i in seq_len(nrow(g))) {
    t <- g$table[i]; cols <- snap[[t]]$columns
    if (g$grain[i] %in% c("curve", "curve_method")) expect_true("curve_id" %in% cols, info = paste(t, "needs curve_id"))
    if (g$grain[i] == "curve_method") expect_true("method" %in% cols, info = paste(t, "needs method"))
    if (g$grain[i] == "exempt") expect_false("curve_id" %in% cols, info = paste(t, "has curve_id: it cannot be an exemption"))
  }
})

test_that("the foreign key to curve_lookup is as recorded", {
  snap <- snapshot_tables(); g <- calib_grain()
  g <- g[g$grain %in% c("curve", "curve_method"), ]
  for (i in seq_len(nrow(g)))
    expect_identical(g$fk_to_lookup[i], if (snap[[g$table[i]]]$fk) "declared" else "none today", info = g$table[i])
  # nine tables are recorded without one
  expect_equal(sum(g$fk_to_lookup == "none today" & g$grain == "curve_method") + sum(g$fk_to_lookup == "none today" & g$grain == "curve"), 9L)
  # every diagnostics result table has the key
  expect_true(all(g$fk_to_lookup[grepl("^calib_diag_", g$table)] == "declared"))
})

test_that("no table copies a column of curve_lookup unless it is recorded", {
  snap <- snapshot_tables(); g <- calib_grain()
  lk <- setdiff(snap$curve_lookup$columns, c("curve_id", "created_at"))
  for (i in which(g$grain %in% c("curve", "curve_method"))) {
    found <- sort(intersect(snap[[g$table[i]]]$columns, lk))
    rec <- sort(strsplit(g$copies_lookup[i], ",")[[1]])
    expect_identical(found, rec, info = g$table[i])
  }
  # the diagnostics tables copy nothing
  expect_true(all(g$copies_lookup[grepl("^calib_diag_", g$table)] == ""))
})

test_that("every diagnostics result table is keyed by run_id, curve_id and method, as the contract says", {
  ctr <- calib_contract()
  for (t in c("calib_diag_curve", "calib_diag_pattern", "calib_diag_finding", "calib_diag_action")) {
    k <- ctr$column[ctr$table == t & ctr$key]
    expect_true(all(c("run_id", "curve_id", "method") %in% k), info = t)
  }
  expect_false(any(c("calib_diag_unit", "calib_diag_unit_curve") %in% calib_grain()$table))
})

test_that("the one table not keyed by curve_id is calib_diag_group, keyed by run, multiplate group, method and fit job", {
  snap <- snapshot_tables(); g <- calib_grain(); ctr <- calib_contract()
  gm <- g[g$grain == "group_method", ]
  # a reviewed exception (0.11.0): a second table at this grain needs its own reviewed edit of this test
  expect_identical(gm$table, "calib_diag_group")
  expect_true(nzchar(gm$reason))
  cols <- snap$calib_diag_group$columns
  expect_true(all(c("run_id", "multiplate_group_id", "method") %in% cols))
  expect_false("curve_id" %in% cols)                       # it is not a per-curve table, and does not pretend to be
  expect_identical(gm$copies_lookup, "")                   # nothing of curve_lookup is copied (the key is the group id itself)
  k <- ctr$column[ctr$table == "calib_diag_group" & ctr$key]
  expect_setequal(k, c("run_id", "multiplate_group_id", "method", "fit_job_id"))
  # the curve rows do not carry the group: detail_json is the curve's slice, the group is found through curve_lookup
  expect_false("multiplate_group_id" %in% snap$calib_diag_curve$columns)
})

test_that("the declaration is pinned: changing a grain changes this digest, in a reviewed commit", {
  g <- calib_grain()
  txt <- paste(sprintf("%s|%s|%s|%s", g$table, g$grain, g$fk_to_lookup, g$copies_lookup), collapse = "\n")
  # bytes written without a platform line ending, so the digest is the same on every system
  f <- tempfile(); on.exit(unlink(f)); writeBin(charToRaw(txt), f)
  expect_identical(unname(tools::md5sum(f)), "a9bfc9c52340a84589e54195b1b96dbe",
                   info = paste("The declared grain changed. If that is intended: a Contract change section in NEWS.md, a version that marks it, and this digest updated in the same commit. Got:", unname(tools::md5sum(f))))
})
