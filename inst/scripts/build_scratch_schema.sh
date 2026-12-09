#!/bin/sh
# build_scratch_schema.sh -- build a throwaway database from the snapshot, with psql.
#
# Usage:   build_scratch_schema.sh DBNAME [SQLDIR]
#
# Creates DBNAME on the server named by the standard libpq variables (PGHOST,
# PGPORT, PGUSER, PGPASSWORD) and loads core_schema.sql then calib_schema.sql into
# it. SQLDIR is the folder holding the two files; by default it is the folder
# installed with curveRcore (inst/sql), found through R. Used by CI, by the
# tests and by generate_migration.sh. It never touches an existing database: it
# stops if DBNAME already exists.
set -eu

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "usage: $0 DBNAME [SQLDIR]" >&2
  exit 2
fi
DB="$1"
SQLDIR="${2:-${CURVERCORE_SQL:-}}"
if [ -z "$SQLDIR" ]; then
  SQLDIR="$(Rscript -e 'cat(system.file("sql", package = "curveRcore"))')"
fi
for f in core_schema.sql calib_schema.sql; do
  if [ ! -f "$SQLDIR/$f" ]; then
    echo "missing $SQLDIR/$f" >&2
    exit 2
  fi
done

PSQL="${PSQL:-psql}"
EXISTS="$("$PSQL" -X -q -At -d postgres -c "SELECT 1 FROM pg_database WHERE datname = '$DB'")"
if [ "$EXISTS" = "1" ]; then
  echo "database $DB already exists; choose another name" >&2
  exit 1
fi
"$PSQL" -X -q -v ON_ERROR_STOP=1 -d postgres -c "CREATE DATABASE \"$DB\""
# Core first, then calib: both are required.
"$PSQL" -X -q -v ON_ERROR_STOP=1 -d "$DB" -f "$SQLDIR/core_schema.sql"
"$PSQL" -X -q -v ON_ERROR_STOP=1 -d "$DB" -f "$SQLDIR/calib_schema.sql"
echo "built $DB from $SQLDIR"
