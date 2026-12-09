# =============================================================================
# schema_drift.R -- compare a database with the snapshot.
#
# The snapshot is the single source of the schema (design note, decision 20).
# `con` is the database to check; `target_con` is a scratch database that the
# operator or CI loaded from the snapshot with psql, on the same server.
# Nothing here changes a database.
# =============================================================================

#' Differences that are known, deliberate and listed, never silently ignored
#'
#' A new database numbers its projects from 1; production's check requires
#' `project_id >= 16` because projects 1 to 15 predate the curve registry
#' (decision 50). The snapshot carries the first; the generator and the drift
#' test list the second as an allowed difference and name it in the script header.
#'
#' @return A data frame with `kind`, `schema`, `tbl`, `name` and `reason`.
#' @export
schema_allowed_differences <- function() {
  data.frame(kind = "constraint", schema = "madi_results", tbl = "curve_lookup",
             name = "curve_lookup_real_project_chk",
             reason = paste("production numbers projects from 16, a new database from 1",
                            "(design note, decision 50)"),
             stringsAsFactors = FALSE)
}

.kinds <- list(
  columns     = list(key = c("schema", "tbl", "col"),
                     cmp = c("type", "notnull", "def", "identity", "generated"),
                     tbl = c("schema", "tbl")),
  sequences   = list(key = c("schema", "name"),
                     cmp = c("type", "start", "increment", "min", "max", "cache", "cycle"),
                     tbl = NULL),
  constraints = list(key = c("schema", "tbl", "name"), cmp = "def", tbl = c("schema", "tbl")),
  indexes     = list(key = c("schema", "name"), cmp = "def", tbl = c("schema", "tbl")),
  views       = list(key = c("schema", "name"), cmp = "def_cmp", tbl = NULL),
  functions   = list(key = c("schema", "name", "args"), cmp = "def", tbl = NULL),
  triggers    = list(key = c("schema", "tbl", "name"), cmp = "def", tbl = c("schema", "tbl"))
)

.kv <- function(d, cols) {
  if (!nrow(d)) return(character(0))
  do.call(paste, c(lapply(d[cols], function(x) ifelse(is.na(x), "", as.character(x))), sep = "\t"))
}

# Compare one kind. Rows of objects that belong to a missing table are flagged
# `new_table`; rows that belong to an extra table are dropped (the table is
# reported once, not column by column).
.diff_kind <- function(src, tgt, spec, missing_tbl, extra_tbl) {
  ks <- .kv(src, spec$key); kt <- .kv(tgt, spec$key)
  missing <- tgt[!kt %in% ks, , drop = FALSE]
  extra <- src[!ks %in% kt, , drop = FALSE]
  missing$new_table <- if (nrow(missing) && !is.null(spec$tbl))
    .kv(missing, spec$tbl) %in% missing_tbl else rep(FALSE, nrow(missing))
  if (nrow(extra) && !is.null(spec$tbl)) extra <- extra[!.kv(extra, spec$tbl) %in% extra_tbl, , drop = FALSE]
  both <- kt[kt %in% ks]
  changed <- tgt[0, , drop = FALSE]
  detail <- character(0)
  if (length(both)) {
    s2 <- src[match(both, ks), , drop = FALSE]; t2 <- tgt[match(both, kt), , drop = FALSE]
    diffs <- lapply(spec$cmp, function(cn) {
      a <- ifelse(is.na(s2[[cn]]), "", as.character(s2[[cn]]))
      b <- ifelse(is.na(t2[[cn]]), "", as.character(t2[[cn]]))
      lab <- if (cn %in% c("def", "def_cmp") && !identical(spec$key[3], "col")) "definition differs"
             else if (cn == "def") paste0("default: ", ifelse(a == "", "(none)", a), " -> ", ifelse(b == "", "(none)", b))
             else paste0(cn, ": ", a, " -> ", b)
      ifelse(a != b, lab, NA_character_)
    })
    m <- do.call(cbind, diffs)
    if (!is.matrix(m)) m <- matrix(m, ncol = length(spec$cmp))
    hit <- rowSums(!is.na(m)) > 0
    changed <- t2[hit, , drop = FALSE]
    detail <- apply(m[hit, , drop = FALSE], 1, function(r) paste(r[!is.na(r)], collapse = "; "))
    if (nrow(changed)) {
      changed$.detail <- detail
      for (cn in spec$cmp) changed[[paste0(".src_", cn)]] <- s2[[cn]][hit]
    }
  }
  list(missing = missing, extra = extra, changed = changed)
}

.allowed_hit <- function(allowed, kind, row) {
  if (is.null(allowed) || !nrow(allowed) || !nrow(row)) return(rep(FALSE, nrow(row)))
  a <- allowed[allowed$kind == kind, , drop = FALSE]
  if (!nrow(a)) return(rep(FALSE, nrow(row)))
  tb <- if ("tbl" %in% names(row)) row$tbl else rep(NA_character_, nrow(row))
  vapply(seq_len(nrow(row)), function(i)
    any(a$schema == row$schema[i] & (is.na(a$tbl) | a$tbl == tb[i]) & a$name == row$name[i]),
    logical(1))
}

# PostgreSQL does not always write a view's text back the same way after a round
# trip, and different server versions write it differently. So views are compared
# on a CANONICAL text: each definition is passed through a TEMPORARY view on the
# target (scratch) server and read back, until it stops changing. The temporary
# view lives in the scratch session and is rolled back; no database that matters is
# written. A definition the scratch server cannot parse (it names an object the
# snapshot does not have) is compared as it is.
.canon_views <- function(target_con, views) {
  views$def_cmp <- views$def
  if (!nrow(views)) return(views)
  DBI::dbExecute(target_con, "BEGIN")
  on.exit(try(DBI::dbExecute(target_con, "ROLLBACK"), silent = TRUE), add = TRUE)
  DBI::dbExecute(target_con, "SET LOCAL search_path = ''")
  for (i in seq_len(nrow(views))) {
    cur <- views$def[i]
    for (pass in 1:4) {
      nxt <- tryCatch({
        DBI::dbExecute(target_con, "SAVEPOINT canon")
        DBI::dbExecute(target_con, paste0("CREATE TEMP VIEW pg_temp.canon_view AS ",
                                          sub("[[:space:];]+$", "", cur)))
        out <- DBI::dbGetQuery(target_con, "SELECT pg_get_viewdef('pg_temp.canon_view'::regclass, true)")[[1]]
        DBI::dbExecute(target_con, "DROP VIEW pg_temp.canon_view")
        DBI::dbExecute(target_con, "RELEASE SAVEPOINT canon")
        out
      }, error = function(e) { try(DBI::dbExecute(target_con, "ROLLBACK TO SAVEPOINT canon"), silent = TRUE); NULL })
      if (is.null(nxt) || identical(nxt, cur)) break
      cur <- nxt
    }
    views$def_cmp[i] <- cur
  }
  views
}

# Both sides, read the same way, with canonical view text.
.introspect_pair <- function(con, target_con) {
  src <- schema_introspect(con); tgt <- schema_introspect(target_con)
  src$views <- .canon_views(target_con, src$views)
  tgt$views <- .canon_views(target_con, tgt$views)
  list(src = src, tgt = tgt)
}

# The full comparison used by schema_drift() and schema_migration_sql().
.schema_diff <- function(src, tgt, allowed = schema_allowed_differences()) {
  kt_s <- .kv(src$tables, c("schema", "name")); kt_t <- .kv(tgt$tables, c("schema", "name"))
  missing_tbl <- kt_t[!kt_t %in% kt_s]; extra_tbl <- kt_s[!kt_s %in% kt_t]
  out <- list(tables = list(missing = tgt$tables[!kt_t %in% kt_s, , drop = FALSE],
                            extra = src$tables[!kt_s %in% kt_t, , drop = FALSE],
                            changed = tgt$tables[0, , drop = FALSE]))
  skip_identity <- function(d) d[is.na(d$owner_kind) | d$owner_kind != "i", , drop = FALSE]
  for (k in names(.kinds)) {
    s <- src[[k]]; t <- tgt[[k]]
    if (k == "sequences") { s <- skip_identity(s); t <- skip_identity(t) }
    out[[k]] <- .diff_kind(s, t, .kinds[[k]], missing_tbl, extra_tbl)
  }
  # The allowed differences are removed from every list, and reported separately.
  singular <- c(constraints = "constraint", indexes = "index", views = "view", functions = "function",
                triggers = "trigger", sequences = "sequence")
  allowed_found <- list()
  for (k in names(singular)) for (part in c("missing", "extra", "changed")) {
    d <- out[[k]][[part]]
    if (!nrow(d)) next
    h <- .allowed_hit(allowed, singular[[k]], d)
    if (any(h)) {
      allowed_found[[length(allowed_found) + 1L]] <- data.frame(
        kind = singular[[k]], schema = d$schema[h], tbl = if ("tbl" %in% names(d)) d$tbl[h] else NA_character_,
        name = d$name[h], status = part, stringsAsFactors = FALSE)
      out[[k]][[part]] <- d[!h, , drop = FALSE]
    }
  }
  # A missing and an extra object on the same table with the SAME definition are most likely one
  # object under two names (a rename), not a new object and a stray one. They are paired here, and
  # reported as a rename for a person to decide; the generator never adds a second copy.
  empty_ren <- data.frame(schema = character(), tbl = character(), old = character(), new = character(),
                          stringsAsFactors = FALSE)
  pair <- function(k, keyfun) {
    m <- out[[k]]$missing; e <- out[[k]]$extra
    out[[k]]$renamed <<- empty_ren
    if (!nrow(m) || !nrow(e)) return(invisible())
    km <- keyfun(m); ke <- keyfun(e)
    hit <- match(km, ke)
    ok <- !is.na(hit) & !duplicated(hit)
    if (!any(ok)) return(invisible())
    out[[k]]$renamed <<- data.frame(schema = m$schema[ok], tbl = m$tbl[ok], old = e$name[hit[ok]],
                                    new = m$name[ok], stringsAsFactors = FALSE)
    out[[k]]$missing <<- m[!ok, , drop = FALSE]
    out[[k]]$extra <<- e[-hit[ok], , drop = FALSE]
    invisible()
  }
  pair("constraints", function(d) paste(d$schema, d$tbl, d$def, sep = "|"))
  pair("indexes", function(d) paste(d$schema, d$tbl, mapply(function(def, nm) sub(paste0(" ", nm, " ON "), " <name> ON ", def, fixed = TRUE), d$def, d$name), sep = "|"))
  out$allowed_found <- if (length(allowed_found)) do.call(rbind, allowed_found) else
    data.frame(kind = character(), schema = character(), tbl = character(), name = character(),
               status = character(), stringsAsFactors = FALSE)
  out$missing_tbl <- missing_tbl
  out
}

.obj_label <- function(kind, d) {
  switch(kind,
    tables = paste0(d$schema, ".", d$name),
    columns = paste0(d$schema, ".", d$tbl, ".", d$col),
    sequences = paste0(d$schema, ".", d$name),
    constraints = paste0(d$schema, ".", d$tbl, ".", d$name),
    indexes = paste0(d$schema, ".", d$name, " (on ", d$tbl, ")"),
    views = paste0(d$schema, ".", d$name),
    functions = paste0(d$schema, ".", d$name, "(", d$args, ")"),
    triggers = paste0(d$schema, ".", d$tbl, ".", d$name))
}

#' Compare a database with the snapshot (the drift test)
#'
#' Introspects the database and a scratch database that was loaded from the
#' snapshot (with psql, on the same server) and reports every difference in
#' tables, columns, types, defaults, nullability, identity, sequences,
#' constraints, indexes, views, functions and triggers. It changes nothing.
#'
#' `status` is `"missing"` (in the snapshot, not in the database), `"extra"` (in
#' the database, not in the snapshot; never dropped by the generator) or
#' `"different"`. Differences listed in [schema_allowed_differences()] are not
#' counted; they are returned in the attribute `allowed`.
#'
#' @param con A DBI connection to the database to check.
#' @param target_con A DBI connection to the scratch database loaded from the
#'   snapshot.
#' @param allowed A data frame as returned by [schema_allowed_differences()].
#' @param error If `TRUE`, stop when there is any difference.
#' @return A data frame with `kind`, `object`, `status` and `detail`, class
#'   `"schema_drift"`; zero rows means no drift.
#' @export
schema_drift <- function(con, target_con, allowed = schema_allowed_differences(), error = FALSE) {
  pr <- .introspect_pair(con, target_con)
  d <- .schema_diff(pr$src, pr$tgt, allowed)
  rows <- list()
  add <- function(kind, part, df, status, detail = NULL) {
    if (!nrow(df)) return()
    rows[[length(rows) + 1L]] <<- data.frame(
      kind = c(tables = "table", columns = "column", sequences = "sequence", constraints = "constraint",
               indexes = "index", views = "view", functions = "function", triggers = "trigger")[[kind]], object = .obj_label(kind, df), status = status,
      detail = if (is.null(detail)) "" else detail, stringsAsFactors = FALSE)
  }
  for (k in c("tables", names(.kinds))) {
    add(k, "missing", d[[k]]$missing, "missing")
    add(k, "extra", d[[k]]$extra, "extra")
    if (nrow(d[[k]]$changed)) add(k, "changed", d[[k]]$changed, "different", d[[k]]$changed$.detail)
  }
  for (k in c("constraints", "indexes")) {
    rn <- d[[k]]$renamed
    if (!is.null(rn) && nrow(rn))
      rows[[length(rows) + 1L]] <- data.frame(
        kind = c(constraints = "constraint", indexes = "index")[[k]],
        object = paste0(rn$schema, ".", rn$tbl, ": ", rn$old, " -> ", rn$new), status = "renamed",
        detail = "same definition under another name", stringsAsFactors = FALSE)
  }
  res <- if (length(rows)) do.call(rbind, rows) else
    data.frame(kind = character(), object = character(), status = character(), detail = character(),
               stringsAsFactors = FALSE)
  rownames(res) <- NULL
  attr(res, "allowed") <- d$allowed_found
  class(res) <- c("schema_drift", "data.frame")
  if (isTRUE(error) && nrow(res))
    stop(sprintf("The database differs from the snapshot in %d place(s); see schema_drift().", nrow(res)), call. = FALSE)
  res
}

#' @export
print.schema_drift <- function(x, ...) {
  if (!nrow(x)) cat("No drift: the database matches the snapshot.\n")
  else {
    cat(sprintf("%d difference(s) between the database and the snapshot:\n", nrow(x)))
    print.data.frame(x, row.names = FALSE, right = FALSE)
  }
  a <- attr(x, "allowed")
  if (!is.null(a) && nrow(a))
    cat(sprintf("Allowed (listed) difference(s): %s\n", paste(paste0(a$schema, ".", a$tbl, ".", a$name), collapse = ", ")))
  invisible(x)
}
