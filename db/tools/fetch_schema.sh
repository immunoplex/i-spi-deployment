#!/usr/bin/env bash
# =============================================================================
# db/tools/fetch_schema.sh -- bring the schema files in db/ to a curveRcore release.
#
#   db/tools/fetch_schema.sh v0.15.2
#
# The database schema is owned by curveRcore: a tested snapshot in two files,
# core_schema.sql and calib_schema.sql, attached to every curveRcore release with a
# SHA256SUMS file. This script downloads both for the given tag, checks them against
# SHA256SUMS, and writes them here as
#
#   db/10_core_schema.sql    (core_schema.sql: projects, raw assay tables, curve registry,
#                              settings functions, *_for_fit views)
#   db/20_calib_schema.sql   (calib_schema.sql: the calib_* tables)
#
# byte for byte, and records the tag in db/CURVERCORE_REF. Nothing else is changed. Then run
# db/tests/load_test.sh and read the diff before committing. Needs curl and sha256sum.
# =============================================================================
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)   # db/, one level above tools/
ref=${1:?usage: db/tools/fetch_schema.sh <curveRcore tag, e.g. v0.15.2>}
base="https://github.com/immunoplex/curveRcore/releases/download/${ref}"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

for f in core_schema.sql calib_schema.sql SHA256SUMS; do
  curl -fsSL -o "$tmp/$f" "$base/$f" || { echo "ERROR: could not download $base/$f (does the release carry the schema assets? curveRcore 0.15.0 or later does)" >&2; exit 1; }
done
( cd "$tmp" && grep -E ' \*?(core|calib)_schema\.sql$' SHA256SUMS | sha256sum -c - ) \
  || { echo "ERROR: checksum mismatch; nothing was written." >&2; exit 1; }

cp "$tmp/core_schema.sql"  "$here/10_core_schema.sql"
cp "$tmp/calib_schema.sql" "$here/20_calib_schema.sql"
printf '%s\n' "$ref" > "$here/CURVERCORE_REF"
echo "db/ now holds the curveRcore $ref schema snapshot."
echo "Next: db/tests/load_test.sh, then read 'git diff --stat db/' and commit."
