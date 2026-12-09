#!/bin/sh
# make_release_assets.sh -- build the files attached to a curveRcore release.
#
# Usage:   make_release_assets.sh OUTDIR [SQLDIR]
#
# Writes into OUTDIR (created if needed):
#   calib_schema.sql   the calib part of the snapshot
#   core_schema.sql    the core part of the snapshot (load it first)
#   history.tar.gz     the migrations of earlier releases, as history and templates
#   SHA256SUMS         checksums of the three files
#
# SQLDIR is the inst/sql folder; by default the one next to this script. The archive
# is built the same way every time (sorted names, fixed times and owners), so the
# same sources always give the same checksum. A new installation checks the files
# with:   sha256sum -c SHA256SUMS
set -eu

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "usage: $0 OUTDIR [SQLDIR]" >&2
  exit 2
fi
OUT="$1"
HERE="$(cd "$(dirname "$0")" && pwd)"
SQLDIR="${2:-$HERE/../sql}"
for f in calib_schema.sql core_schema.sql history/MANIFEST.csv; do
  if [ ! -f "$SQLDIR/$f" ]; then
    echo "missing $SQLDIR/$f" >&2
    exit 2
  fi
done

mkdir -p "$OUT"
cp "$SQLDIR/calib_schema.sql" "$OUT/calib_schema.sql"
cp "$SQLDIR/core_schema.sql" "$OUT/core_schema.sql"
( cd "$SQLDIR" && tar --sort=name --mtime='1970-01-01 00:00:00' --owner=0 --group=0 --numeric-owner \
    -cf - history | gzip -n ) > "$OUT/history.tar.gz"
( cd "$OUT" && sha256sum calib_schema.sql core_schema.sql history.tar.gz > SHA256SUMS && sha256sum -c SHA256SUMS )
echo "release assets written to $OUT"
