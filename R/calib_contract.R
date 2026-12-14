# =============================================================================
# calib_contract.R -- the registry of the tables the data contract describes, and
# the checks that use it (design note, decisions 11, 20, 31 and 45).
#
# THE BASIS RULE: curve_id of curve_lookup is the basis of every per-fit result. See
# calib_grain() (R/grain_contract.R) for the declared grain of every table.
#
# The contract covers a GROWING SUBSET of the schema: the tables below, each with
# its columns, types, keys and a description. inst/sql/calib_schema.sql holds the
# DDL; tests keep the two in step. A dependent (the worker, the app, the pattern
# package) declares what it uses and checks it with check_schema().
# =============================================================================

# short name used inside the contract files -> table in the database
.CONTRACT_TABLES <- c(
  sample = "calib_weights", fit = "calib_weights_fit",
  controls = "calib_controls", standards = "calib_standards",
  control_reference = "control_reference",
  run = "calib_diag_run", curve = "calib_diag_curve", group = "calib_diag_group", pattern = "calib_diag_pattern",
  finding = "calib_diag_finding", action = "calib_diag_action",
  rules = "calib_diag_rules", card = "calib_diag_card", topic = "calib_diag_topic",
  ledger = "schema_migrations", help = "calib_schema_help")

# what each table is for: kind and a one-line description
.contract_table_info <- function() {
  i <- function(short, kind, description)
    data.frame(short = short, kind = kind, description = description, stringsAsFactors = FALSE)
  rbind(
    i("sample", "result", "Precision weights per sample (curveRweights)."),
    i("fit", "result", "One row per fitted precision-weight model."),
    i("controls", "result", "Modelled estimates for each control well."),
    i("standards", "result", "Modelled estimates for each calibrator, with recovery."),
    i("control_reference", "reference", "Assigned values and limits of the control materials."),
    i("run", "result", "One row per evaluation of an experiment by the fit diagnostics."),
    i("curve", "result", "One row per curve and method of an evaluation, with the curve's detail."),
    i("group", "result", "The detail shared by the curves fitted together, one row per run, multiplate group and method (0.11.0; the one diagnostics table not keyed by curve_id)."),
    i("pattern", "result", "One row per curve, method and pattern."),
    i("finding", "result", "One row per curve, method and finding of the fit diagnostic report."),
    i("action", "result", "One row per curve, method and action of the experiment's strategy."),
    i("rules", "reference", "One row per published rule version of the card library."),
    i("card", "reference", "One row per rule version and pattern card."),
    i("topic", "reference", "One row per rule version and help topic."),
    i("ledger", "ledger", "One row per snapshot load or applied generated script."),
    i("help", "help", "Notes on the tables and columns of the schema."))
}

.registry <- function() {
  w <- weights_contract("all"); w$scope <- w$models; w$models <- NULL
  p <- point_estimates_contract("all"); p$scope <- NA_character_
  d <- rbind(.diag_contract_rows(), .ledger_contract_rows())
  d$scope <- NA_character_
  keep <- c("table", "column", "type", "key", "nullable", "added_in", "scope", "description")
  x <- rbind(w[keep], p[keep], d[keep])
  x$short <- x$table
  x$table <- unname(.CONTRACT_TABLES[x$short])
  x$removed_in <- NA_character_
  x$key_position <- NA_integer_
  for (t in unique(x$table)) {
    k <- which(x$table == t & x$key)
    x$key_position[k] <- seq_along(k)
  }
  info <- .contract_table_info()
  x$kind <- info$kind[match(x$short, info$short)]
  x <- x[, c("table", "kind", "column", "type", "key", "key_position", "nullable",
             "added_in", "removed_in", "scope", "description", "short")]
  rownames(x) <- NULL
  x
}

#' The data contract: the tables and columns the schema promises
#'
#' The registry of every table the contract describes (a growing subset of the
#' schema), one row per column: its type, whether it is part of the primary key and
#' where, whether it may be empty, the version that added it, the model or group
#' it belongs to, and a description. It joins the older [weights_contract()] and
#' [point_estimates_contract()] to the tables added in schema 0.9.0 (stored fit
#' diagnostics and pattern results, the card library, the schema ledger and the
#' schema help notes). The DDL is in the snapshot ([calib_schema_sql()]); a test
#' keeps the two in step, and [check_schema()] checks a database against it.
#'
#' @param table Optional table name (for example `"calib_diag_run"`) or several.
#' @return A data frame with `table`, `kind` (result, reference, ledger or help),
#'   `column`, `type`, `key`, `key_position`, `nullable`, `added_in`, `removed_in`,
#'   `scope`, `description` and `short` (the name used by the older contract
#'   functions).
#' @seealso [calib_contract_tables()], [check_schema()]
#' @examples
#' head(calib_contract("calib_diag_run")[, c("column", "type", "nullable")])
#' @export
calib_contract <- function(table = NULL) {
  x <- .registry()
  if (!is.null(table)) {
    bad <- setdiff(table, x$table)
    if (length(bad))
      stop("not a table of the data contract: ", paste(bad, collapse = ", "), call. = FALSE)
    x <- x[x$table %in% table, , drop = FALSE]
  }
  rownames(x) <- NULL
  x
}

#' The tables of the data contract
#'
#' @param kind Optional: keep only `"result"`, `"reference"`, `"ledger"` or `"help"`
#'   tables.
#' @return A data frame with `table`, `kind`, `n_columns`, `n_key_columns`,
#'   `added_in` (the first version that has a column of it) and `description`.
#' @seealso [calib_contract()]
#' @examples
#' calib_contract_tables()
#' @export
calib_contract_tables <- function(kind = NULL) {
  x <- .registry(); info <- .contract_table_info()
  tb <- unique(x[, c("table", "short", "kind")])
  out <- data.frame(
    table = tb$table, kind = tb$kind,
    n_columns = as.integer(table(x$table)[tb$table]),
    n_key_columns = as.integer(tapply(x$key, x$table, sum)[tb$table]),
    added_in = vapply(tb$table, function(t) as.character(min(numeric_version(x$added_in[x$table == t]))), ""),
    description = info$description[match(tb$short, info$short)], stringsAsFactors = FALSE)
  if (!is.null(kind)) out <- out[out$kind %in% kind, , drop = FALSE]
  rownames(out) <- NULL
  out
}

#' The text of the installed schema snapshot
#'
#' The snapshot is the single source of the database schema: `core_schema.sql`
#' (projects, the raw assay tables, the curve registry, the settings functions and
#' views) then `calib_schema.sql` (the `calib_*` tables). Both are required and are
#' loaded in that order with psql. A new installation normally takes the files from
#' the release, which carries checksums; this is a convenience.
#'
#' @param which `"calib"`, `"core"` or `"both"` (default; core first).
#' @return A character vector of lines.
#' @examples
#' length(calib_schema_sql("calib"))
#' @export
calib_schema_sql <- function(which = c("both", "calib", "core")) {
  which <- match.arg(which)
  dir <- system.file("sql", package = "curveRcore")
  if (!nzchar(dir)) dir <- file.path("inst", "sql")
  f <- c(core = file.path(dir, "core_schema.sql"), calib = file.path(dir, "calib_schema.sql"))
  f <- if (which == "both") f else f[which]
  if (!all(file.exists(f))) stop("the schema snapshot files were not found", call. = FALSE)
  unlist(lapply(f, readLines, warn = FALSE), use.names = FALSE)
}

.norm_type <- function(x) {
  x <- tolower(trimws(x))
  x <- sub("^varchar", "character varying", x)
  x[x %in% c("timestamptz")] <- "timestamp with time zone"
  x[x %in% c("timestamp")] <- "timestamp without time zone"
  x[x %in% c("int", "int4")] <- "integer"
  x[x %in% c("int8")] <- "bigint"
  x[x %in% c("float8")] <- "double precision"
  x[x %in% c("bool")] <- "boolean"
  x
}

#' Check a database against the contract and against what a program uses
#'
#' For a dependent (the worker, the app, the pattern package): checks that every
#' table and column it declares exists in the database, and, where the data contract
#' describes the table, that the column has the type and the nullability the
#' contract gives. With `uses = NULL` it checks every table of the contract. It
#' reads only. Declare what a program uses as a named list: the table (optionally
#' `"schema.table"`; the schema defaults to `madi_results`) mapped to a character
#' vector of column names; a *named* vector gives the type expected for a column that
#' the contract does not describe, for example `c(curve_id = "bigint")`.
#'
#' @param con A DBI connection to PostgreSQL.
#' @param uses A named list as described, or `NULL` for the whole contract.
#' @param error If `TRUE` (default), stop when anything is wrong.
#' @return A data frame of problems (`table`, `column`, `problem`), invisibly when
#'   empty; class `"schema_check"`.
#' @seealso [calib_contract()], [schema_drift()]
#' @export
check_schema <- function(con, uses = NULL, error = TRUE) {
  s <- schema_introspect(con); cols <- s$columns
  ctr <- .registry()
  if (is.null(uses)) uses <- lapply(split(ctr$column, ctr$table), identity)
  problems <- list()
  add <- function(tb, col, why)
    problems[[length(problems) + 1L]] <<- data.frame(table = tb, column = col, problem = why,
                                                      stringsAsFactors = FALSE)
  for (tb in names(uses)) {
    sch <- if (grepl(".", tb, fixed = TRUE)) sub("[.].*$", "", tb) else "madi_results"
    nm <- sub("^.*[.]", "", tb)
    have <- cols[cols$schema == sch & cols$tbl == nm, , drop = FALSE]
    if (!nrow(have)) { add(tb, NA_character_, "table missing"); next }
    u <- uses[[tb]]
    want <- if (is.null(names(u))) u else names(u)
    exp_type <- if (is.null(names(u))) rep(NA_character_, length(u)) else unname(u)
    for (i in seq_along(want)) {
      cn <- want[i]; h <- have[have$col == cn, , drop = FALSE]
      if (!nrow(h)) { add(tb, cn, "column missing"); next }
      cr <- ctr[ctr$table == nm & ctr$column == cn, , drop = FALSE]
      if (nrow(cr)) {
        if (.norm_type(cr$type) != .norm_type(h$type))
          add(tb, cn, paste0("type differs: the contract gives ", cr$type, ", the database has ", h$type))
        if (isTRUE(!cr$nullable) != isTRUE(h$notnull))
          add(tb, cn, paste0("nullability differs: the contract says ",
                             if (cr$nullable) "may be empty" else "required",
                             ", the database says ", if (h$notnull) "required" else "may be empty"))
      } else if (!is.na(exp_type[i]) && .norm_type(exp_type[i]) != .norm_type(h$type)) {
        add(tb, cn, paste0("type differs: expected ", exp_type[i], ", the database has ", h$type))
      }
    }
  }
  res <- if (length(problems)) do.call(rbind, problems) else
    data.frame(table = character(), column = character(), problem = character(), stringsAsFactors = FALSE)
  rownames(res) <- NULL
  class(res) <- c("schema_check", "data.frame")
  if (isTRUE(error) && nrow(res))
    stop(sprintf("The database does not match what was declared in %d place(s); see check_schema().", nrow(res)), call. = FALSE)
  if (nrow(res)) res else invisible(res)
}

#' @export
print.schema_check <- function(x, ...) {
  if (!nrow(x)) cat("The database matches the contract and everything declared.\n")
  else { cat(sprintf("%d problem(s):\n", nrow(x))); print.data.frame(x, row.names = FALSE, right = FALSE) }
  invisible(x)
}

#' Report the schema state of a database
#'
#' Read only. Reports the calib schema version recorded in the database, the version
#' this package expects, whether the database is compatible (its version is at
#' least the package's), the rows of the schema ledger when there is one, and the
#' database's structure fingerprint. With a scratch database loaded from the
#' snapshot (`target_con`, on the same server) it also compares the fingerprints.
#'
#' @param con A DBI connection to PostgreSQL.
#' @param target_con Optional connection to a scratch database loaded from the snapshot.
#' @return A list of class `"schema_status"`.
#' @seealso [schema_drift()], [schema_migration_sql()]
#' @export
schema_status <- function(con, target_con = NULL) {
  .need_dbi()
  q <- function(sql) tryCatch(DBI::dbGetQuery(con, sql), error = function(e) NULL)
  v <- q(paste("SELECT version, applied_at FROM madi_results.schema_version",
               "WHERE component = 'calib_schema' ORDER BY applied_at DESC LIMIT 1"))
  rec <- if (!is.null(v) && nrow(v)) v$version[1] else NA_character_
  led <- q(paste("SELECT id, kind, schema_version, curvercore_version, review_pending, applied_at, applied_by",
                 "FROM madi_results.schema_migrations ORDER BY id"))
  fp <- schema_fingerprint(con)
  out <- list(recorded_version = rec, package_version = calib_schema_version(),
              compatible = !is.na(rec) && numeric_version(rec) >= numeric_version(calib_schema_version()),
              ledger = led, fingerprint = fp,
              snapshot_fingerprint = if (!is.null(target_con)) schema_fingerprint(target_con) else NA_character_)
  out$matches_snapshot <- if (is.na(out$snapshot_fingerprint)) NA else identical(fp, out$snapshot_fingerprint)
  class(out) <- "schema_status"
  out
}

#' @export
print.schema_status <- function(x, ...) {
  cat("Recorded calib schema version:", if (is.na(x$recorded_version)) "(none)" else x$recorded_version, "\n")
  cat("This package expects:         ", x$package_version, "\n")
  cat("Compatible:                   ", if (x$compatible) "yes" else "NO (the database is older than the package)", "\n")
  cat("Structure fingerprint:        ", x$fingerprint, "\n")
  if (!is.na(x$snapshot_fingerprint))
    cat("Snapshot fingerprint:         ", x$snapshot_fingerprint, if (isTRUE(x$matches_snapshot)) " (same)" else " (DIFFERENT: run schema_drift())", "\n")
  if (is.null(x$ledger)) cat("Ledger: none (the database has no schema_migrations table)\n")
  else { cat("Ledger:", nrow(x$ledger), "row(s)\n"); if (nrow(x$ledger)) print.data.frame(x$ledger, row.names = FALSE) }
  invisible(x)
}
