# =============================================================================
# schema_introspect.R -- read the structure of a PostgreSQL database.
#
# Part of the schema tools (design note, decisions 20, 36, 42, 45). These
# functions only READ: every query runs in a READ ONLY transaction that is rolled
# back, with an empty search_path so that the text PostgreSQL writes for
# constraints, defaults, views, functions and triggers is fully qualified and so
# comparable between two databases on the SAME server. (Between servers of
# different versions the text can differ; the generator therefore builds its
# scratch database on the target's own server.)
# =============================================================================

#' The schemas the schema tools manage
#'
#' @return A list with `schemas` (all objects in these schemas are managed) and
#'   `extra_functions` (functions outside those schemas that a managed trigger
#'   calls, as `"schema.name"`).
#' @export
schema_scope <- function() {
  list(schemas = c("madi_results", "madi_lumi_users"),
       extra_functions = "public.add_project_access_key")
}

.sq <- function(x) paste0("'", gsub("'", "''", x, fixed = TRUE), "'")
.qi <- function(x) paste0('"', gsub('"', '""', x, fixed = TRUE), '"')
.qn <- function(schema, name) paste0(.qi(schema), ".", .qi(name))
.in_list <- function(x) paste(.sq(x), collapse = ", ")

.need_dbi <- function() {
  if (!requireNamespace("DBI", quietly = TRUE))
    stop("The schema tools need the DBI package and a DBI connection to PostgreSQL.", call. = FALSE)
}

# Run `fun(con)` inside a read-only transaction with an empty search_path, then
# roll back. Nothing is changed in the database.
.ro_tx <- function(con, fun) {
  .need_dbi()
  DBI::dbExecute(con, "BEGIN READ ONLY")
  on.exit(try(DBI::dbExecute(con, "ROLLBACK"), silent = TRUE), add = TRUE)
  DBI::dbExecute(con, "SET LOCAL search_path = ''")
  fun(con)
}

.sql_columns <- function(schemas) paste0("
SELECT n.nspname AS schema, c.relname AS tbl, a.attnum AS ord, a.attname AS col,
       format_type(a.atttypid, a.atttypmod) AS type, a.attnotnull AS notnull,
       pg_get_expr(d.adbin, d.adrelid) AS def, a.attidentity::text AS identity,
       a.attgenerated::text AS generated
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
LEFT JOIN pg_attrdef d ON d.adrelid = c.oid AND d.adnum = a.attnum
WHERE n.nspname IN (", .in_list(schemas), ") AND c.relkind IN ('r', 'p')
ORDER BY n.nspname, c.relname, a.attnum")

.sql_tables <- function(schemas) paste0("
SELECT n.nspname AS schema, c.relname AS name
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname IN (", .in_list(schemas), ") AND c.relkind IN ('r', 'p')
ORDER BY 1, 2")

.sql_sequences <- function(schemas) paste0("
SELECT n.nspname AS schema, c.relname AS name, format_type(s.seqtypid, NULL) AS type,
       s.seqstart::text AS start, s.seqincrement::text AS increment, s.seqmin::text AS min,
       s.seqmax::text AS max, s.seqcache::text AS cache, s.seqcycle AS cycle,
       tn.nspname AS owner_schema, t.relname AS owner_table, a.attname AS owner_col,
       d.deptype::text AS owner_kind
FROM pg_sequence s
JOIN pg_class c ON c.oid = s.seqrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
LEFT JOIN pg_depend d ON d.objid = c.oid AND d.classid = 'pg_class'::regclass
     AND d.refclassid = 'pg_class'::regclass AND d.deptype IN ('a', 'i')
LEFT JOIN pg_class t ON t.oid = d.refobjid
LEFT JOIN pg_namespace tn ON tn.oid = t.relnamespace
LEFT JOIN pg_attribute a ON a.attrelid = d.refobjid AND a.attnum = d.refobjsubid
WHERE n.nspname IN (", .in_list(schemas), ")
ORDER BY 1, 2")

.sql_constraints <- function(schemas) paste0("
SELECT n.nspname AS schema, c.relname AS tbl, k.conname AS name, k.contype::text AS type,
       pg_get_constraintdef(k.oid) AS def,
       (SELECT string_agg(a.attname, ',' ORDER BY u.ord)
          FROM unnest(k.conkey) WITH ORDINALITY u(attnum, ord)
          JOIN pg_attribute a ON a.attrelid = k.conrelid AND a.attnum = u.attnum) AS cols,
       rn.nspname AS ref_schema, rc.relname AS ref_table,
       (SELECT string_agg(a.attname, ',' ORDER BY u.ord)
          FROM unnest(k.confkey) WITH ORDINALITY u(attnum, ord)
          JOIN pg_attribute a ON a.attrelid = k.confrelid AND a.attnum = u.attnum) AS ref_cols
FROM pg_constraint k
JOIN pg_class c ON c.oid = k.conrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
LEFT JOIN pg_class rc ON rc.oid = k.confrelid
LEFT JOIN pg_namespace rn ON rn.oid = rc.relnamespace
WHERE n.nspname IN (", .in_list(schemas), ") AND k.contype IN ('p', 'u', 'f', 'c')
  AND c.relkind IN ('r', 'p')
ORDER BY 1, 2, 3")

.sql_indexes <- function(schemas) paste0("
SELECT n.nspname AS schema, t.relname AS tbl, ic.relname AS name,
       pg_get_indexdef(i.indexrelid) AS def
FROM pg_index i
JOIN pg_class ic ON ic.oid = i.indexrelid
JOIN pg_class t ON t.oid = i.indrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname IN (", .in_list(schemas), ")
  AND NOT EXISTS (SELECT 1 FROM pg_constraint k WHERE k.conindid = i.indexrelid)
ORDER BY 1, 3")

.sql_views <- function(schemas) paste0("
SELECT n.nspname AS schema, c.relname AS name, pg_get_viewdef(c.oid, true) AS def
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname IN (", .in_list(schemas), ") AND c.relkind = 'v'
ORDER BY 1, 2")

.sql_view_columns <- function(schemas) paste0("
SELECT n.nspname AS schema, c.relname AS name, a.attnum AS ord, a.attname AS col,
       format_type(a.atttypid, a.atttypmod) AS type
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
WHERE n.nspname IN (", .in_list(schemas), ") AND c.relkind = 'v'
ORDER BY 1, 2, 3")

.sql_functions <- function(schemas, extra) {
  ex <- if (length(extra)) paste0(" OR (n.nspname || '.' || p.proname) IN (", .in_list(extra), ")") else ""
  paste0("
SELECT n.nspname AS schema, p.proname AS name,
       pg_get_function_identity_arguments(p.oid) AS args,
       pg_get_function_result(p.oid) AS result,
       pg_get_functiondef(p.oid) AS def
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.prokind IN ('f', 'p') AND (n.nspname IN (", .in_list(schemas), ")", ex, ")
ORDER BY 1, 2, 3")
}

.sql_triggers <- function(schemas) paste0("
SELECT n.nspname AS schema, c.relname AS tbl, t.tgname AS name, pg_get_triggerdef(t.oid) AS def
FROM pg_trigger t
JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE NOT t.tgisinternal AND n.nspname IN (", .in_list(schemas), ")
ORDER BY 1, 2, 3")

#' Read the structure of a database
#'
#' Introspects tables, columns, sequences, constraints, indexes, views, functions
#' and triggers of the managed schemas ([schema_scope()]). Read only: the queries
#' run in a read-only transaction that is rolled back.
#'
#' @param con A DBI connection to PostgreSQL.
#' @param scope A list as returned by [schema_scope()].
#' @return A list of data frames, class `"schema_structure"`.
#' @export
schema_introspect <- function(con, scope = schema_scope()) {
  s <- scope$schemas
  out <- .ro_tx(con, function(con) {
    q <- function(sql) {
      d <- DBI::dbGetQuery(con, sql)
      d[] <- lapply(d, function(x) if (inherits(x, "integer64")) as.numeric(x) else x)
      d
    }
    list(tables = q(.sql_tables(s)), columns = q(.sql_columns(s)),
         sequences = q(.sql_sequences(s)), constraints = q(.sql_constraints(s)),
         indexes = q(.sql_indexes(s)), views = q(.sql_views(s)),
         view_columns = q(.sql_view_columns(s)),
         functions = q(.sql_functions(s, scope$extra_functions)),
         triggers = q(.sql_triggers(s)))
  })
  out$scope <- scope
  structure(out, class = "schema_structure")
}

# The SQL of the structure fingerprint: an md5 over the managed schemas' columns,
# constraints and indexes, in a fixed order. It is run both here and inside the
# generated script's precondition, so the two agree by construction.
# The structure fingerprint is meant to stay the same for the same structure on different server
# versions (a script generated from a copy loaded on one version is run on a database of
# another). So constraints and indexes enter it by name, kind, columns and targets, NOT by the
# text PostgreSQL writes for a check expression or an index, which differs between versions
# (a change inside a check expression is found by schema_drift(), not by the fingerprint).
.fingerprint_sql <- function(schemas) paste0("
SELECT md5(coalesce(string_agg(x, '|' ORDER BY x), '')) FROM (
  SELECT 'c:' || n.nspname || '.' || c.relname || '.' || a.attname || ':' ||
         format_type(a.atttypid, a.atttypmod) || ':' || a.attnotnull::text || ':' ||
         coalesce(pg_get_expr(d.adbin, d.adrelid), '') AS x
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
  LEFT JOIN pg_attrdef d ON d.adrelid = c.oid AND d.adnum = a.attnum
  WHERE n.nspname IN (", .in_list(schemas), ") AND c.relkind IN ('r', 'p')
  UNION ALL
  SELECT 'k:' || n.nspname || '.' || c.relname || '.' || k.conname || ':' || k.contype::text || ':' ||
         coalesce((SELECT string_agg(a.attname, ',' ORDER BY u.ord)
                     FROM unnest(k.conkey) WITH ORDINALITY u(attnum, ord)
                     JOIN pg_attribute a ON a.attrelid = k.conrelid AND a.attnum = u.attnum), '') || ':' ||
         coalesce(k.confrelid::regclass::text, '') || ':' ||
         coalesce((SELECT string_agg(a.attname, ',' ORDER BY u.ord)
                     FROM unnest(k.confkey) WITH ORDINALITY u(attnum, ord)
                     JOIN pg_attribute a ON a.attrelid = k.confrelid AND a.attnum = u.attnum), '')
  FROM pg_constraint k JOIN pg_class c ON c.oid = k.conrelid JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname IN (", .in_list(schemas), ") AND k.contype IN ('p', 'u', 'f', 'c') AND c.relkind IN ('r', 'p')
  UNION ALL
  SELECT 'i:' || n.nspname || '.' || ic.relname || ':' || t.relname || ':' || i.indisunique::text || ':' ||
         coalesce((SELECT string_agg(a.attname, ',' ORDER BY u.ord)
                     FROM unnest(i.indkey::int2[]) WITH ORDINALITY u(attnum, ord)
                     JOIN pg_attribute a ON a.attrelid = i.indrelid AND a.attnum = u.attnum), '') || ':' ||
         (i.indexprs IS NOT NULL)::text || ':' || (i.indpred IS NOT NULL)::text
  FROM pg_index i JOIN pg_class ic ON ic.oid = i.indexrelid JOIN pg_class t ON t.oid = i.indrelid
  JOIN pg_namespace n ON n.oid = t.relnamespace
  WHERE n.nspname IN (", .in_list(schemas), ")
) s")

#' The structure fingerprint of a database
#'
#' An md5 over the columns (name, type, nullability, default), the constraints (name, kind,
#' columns, referenced table and columns) and the indexes (name, table, uniqueness, columns)
#' of the managed schemas. A generated migration records it and checks it before changing
#' anything, so a script made for one database is not run blindly on another. It does not
#' include the text of check expressions, view and function bodies, which PostgreSQL writes
#' differently from one server version to another; [schema_drift()] compares those.
#'
#' @inheritParams schema_introspect
#' @return A character string.
#' @export
schema_fingerprint <- function(con, scope = schema_scope()) {
  .ro_tx(con, function(con) as.character(DBI::dbGetQuery(con, .fingerprint_sql(scope$schemas))[[1]]))
}
