#!/usr/bin/env bash
# =============================================================================
# db/tools/check_schema_files.sh -- check that the schema files in db/ are exactly the files of the
# curveRcore release named in db/CURVERCORE_REF.
#
#   db/tools/check_schema_files.sh
#
# Downloads only the release's SHA256SUMS (a few hundred bytes) and compares it with the
# hashes of db/10_core_schema.sql and db/20_calib_schema.sql. Fails if either differs or
# if the tag has no schema assets. This keeps the copies from drifting away from the single
# source (the curveRcore release); run in CI. Needs curl and sha256sum.
# =============================================================================
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)   # db/, one level above tools/
ref=$(tr -d '[:space:]' < "$here/CURVERCORE_REF")
[ -n "$ref" ] || { echo "ERROR: db/CURVERCORE_REF is empty" >&2; exit 1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
curl -fsSL -o "$tmp/SHA256SUMS" "https://github.com/immunoplex/curveRcore/releases/download/${ref}/SHA256SUMS" \
  || { echo "ERROR: no SHA256SUMS for curveRcore $ref (a release with schema assets is 0.15.0 or later)" >&2; exit 1; }
want_core=$(grep -E ' \*?core_schema\.sql$' "$tmp/SHA256SUMS" | cut -d' ' -f1)
want_calib=$(grep -E ' \*?calib_schema\.sql$' "$tmp/SHA256SUMS" | cut -d' ' -f1)
have_core=$(sha256sum "$here/10_core_schema.sql" | cut -d' ' -f1)
have_calib=$(sha256sum "$here/20_calib_schema.sql" | cut -d' ' -f1)
status=0
if [ "$have_core" = "$want_core" ]; then echo "ok   10_core_schema.sql  = curveRcore $ref core_schema.sql"; else echo "FAIL 10_core_schema.sql differs from curveRcore $ref core_schema.sql" >&2; status=1; fi
if [ "$have_calib" = "$want_calib" ]; then echo "ok   20_calib_schema.sql = curveRcore $ref calib_schema.sql"; else echo "FAIL 20_calib_schema.sql differs from curveRcore $ref calib_schema.sql" >&2; status=1; fi
[ $status -eq 0 ] || echo "Run db/tools/fetch_schema.sh $ref to restore the files, or change db/CURVERCORE_REF with it." >&2
exit $status
