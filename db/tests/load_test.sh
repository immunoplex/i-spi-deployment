#!/usr/bin/env bash
# Load db/*.sql into a throwaway PostgreSQL and run smoke checks.
# Usage: db/tests/load_test.sh [PG_BIN]   (PG_BIN: directory with initdb, pg_ctl, psql)
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
PG_BIN=${1:-$(dirname "$(command -v initdb 2>/dev/null || echo /usr/lib/postgresql/16/bin/initdb)")}
port=$((55000 + RANDOM % 900)); dir=$(mktemp -d)
trap '"$PG_BIN/pg_ctl" -D "$dir/data" -m fast stop >/dev/null 2>&1 || true; rm -rf "$dir"' EXIT
"$PG_BIN/initdb" -D "$dir/data" -U postgres --auth=trust -E UTF8 >/dev/null
# Unix socket in the temp dir: Debian/Ubuntu builds default to /var/run/postgresql,
# which an ordinary user (e.g. a CI runner) cannot write. Windows builds skip it.
sock=""; case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) ;; *) sock=" -k $dir" ;; esac
"$PG_BIN/pg_ctl" -D "$dir/data" -o "-p $port$sock" -l "$dir/pg.log" -w start >/dev/null \
  || { cat "$dir/pg.log" >&2; exit 1; }
psql() { "$PG_BIN/psql" -X -q -v ON_ERROR_STOP=1 -h localhost -p "$port" -U postgres -d postgres "$@"; }
# One session, exactly as db/README.md documents it (cat ... | psql). Twice: the whole set is
# repeatable (curveRcore's snapshot, the seeds and the export schema are all idempotent), and the
# second load must change nothing.
echo "load $(cd "$here" && ls [0-9][0-9]_*.sql | tr '
' ' ') (curveRcore $(tr -d '[:space:]' < "$here/CURVERCORE_REF"))"
cat "$here"/[0-9][0-9]_*.sql | psql >/dev/null
"$PG_BIN/pg_dump" -h localhost -p "$port" -U postgres --schema-only --no-owner --no-privileges postgres | grep -Ev 'restrict ' > "$dir/first.sql"
cat "$here"/[0-9][0-9]_*.sql | psql >/dev/null
"$PG_BIN/pg_dump" -h localhost -p "$port" -U postgres --schema-only --no-owner --no-privileges postgres | grep -Ev 'restrict ' > "$dir/second.sql"
cmp -s "$dir/first.sql" "$dir/second.sql" || { echo "FAIL: a second load changed the schema" >&2; diff "$dir/first.sql" "$dir/second.sql" | head -20 >&2; exit 1; }
echo "ok second load changes nothing"
# the schema version the snapshot records is the one the database reports
expected=$(grep -o "'calib_schema', '[0-9][0-9.]*'" "$here/20_calib_schema.sql" | head -1 | grep -o "[0-9][0-9.]*")
psql -A -t -v expected="$expected" -f "$here/tests/smoke.sql"
if [ -n "${DUMP_TO:-}" ]; then
  "$PG_BIN/pg_dump" -h localhost -p "$port" -U postgres --schema-only --no-owner --no-privileges postgres > "$DUMP_TO"
fi
echo "OK"
