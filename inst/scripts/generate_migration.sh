#!/bin/sh
# generate_migration.sh -- write the migration script that brings an existing
# database to the snapshot. Nothing in the source database is changed.
#
# Usage:   generate_migration.sh SOURCE_DB OUTPUT.sql [SQLDIR]
#
# Needs R with curveRcore, DBI and RPostgres, and psql. Connection settings are the
# standard libpq variables (PGHOST, PGPORT, PGUSER, PGPASSWORD). The role needs
# READ access to the structure of SOURCE_DB (the catalogue) and the right to
# create a scratch database on the same server: the scratch database is built from
# the snapshot (build_scratch_schema.sh) and removed at the end. The same server
# matters: PostgreSQL writes view and constraint text differently from one version
# to another, and the comparison must read both sides the same way.
#
# The script is only WRITTEN to OUTPUT.sql. Read it, decide each REVIEW block, then
# run it as the table owner:   psql -v ON_ERROR_STOP=1 -f OUTPUT.sql SOURCE_DB
set -eu

if [ $# -lt 2 ] || [ $# -gt 3 ]; then
  echo "usage: $0 SOURCE_DB OUTPUT.sql [SQLDIR]" >&2
  exit 2
fi
SRC="$1"
OUT="$2"
SQLDIR="${3:-${CURVERCORE_SQL:-}}"
HERE="$(cd "$(dirname "$0")" && pwd)"
if [ -z "$SQLDIR" ]; then
  SQLDIR="$(Rscript -e 'cat(system.file("sql", package = "curveRcore"))')"
fi

SCRATCH="curvercore_scratch_$$"
PSQL="${PSQL:-psql}"
cleanup() {
  "$PSQL" -X -q -d postgres -c "DROP DATABASE IF EXISTS \"$SCRATCH\" WITH (FORCE)" >/dev/null 2>&1 || true
}
trap cleanup EXIT

sh "$HERE/build_scratch_schema.sh" "$SCRATCH" "$SQLDIR"

RFILE="$(mktemp "${TMPDIR:-/tmp}/generate_migration.XXXXXX.R")"
trap 'cleanup; rm -f "$RFILE"' EXIT
cat > "$RFILE" <<'RSCRIPT'
suppressMessages(library(curveRcore))
src <- DBI::dbConnect(RPostgres::Postgres(), dbname = Sys.getenv("SRC_DB"))
tgt <- DBI::dbConnect(RPostgres::Postgres(), dbname = Sys.getenv("TGT_DB"))
on.exit({ DBI::dbDisconnect(src); DBI::dbDisconnect(tgt) })
d <- Sys.getenv("SQL_DIR")
m <- schema_migration_sql(src, tgt, file = Sys.getenv("OUT_FILE"),
                          snapshot_files = file.path(d, c("core_schema.sql", "calib_schema.sql")))
cat(sprintf("%d executable statement(s), %d REVIEW block(s); written to %s
",
            attr(m, "n_executable"), attr(m, "n_review"), Sys.getenv("OUT_FILE")))
RSCRIPT
SRC_DB="$SRC" TGT_DB="$SCRATCH" OUT_FILE="$OUT" SQL_DIR="$SQLDIR" Rscript --vanilla "$RFILE"
