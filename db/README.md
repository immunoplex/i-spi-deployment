# Database schema

Everything a new, empty PostgreSQL database needs to run I-SPI and i-spi-compute: the
tables, views, functions, triggers and sequences, and the default settings. No project or
assay data.

**The schema is owned by [curveRcore](https://github.com/immunoplex/curveRcore), not by this
folder.** curveRcore releases it as a tested snapshot in two files, `core_schema.sql` and
`calib_schema.sql` (both required, core first), with a `SHA256SUMS` file. This folder holds
exact copies of the snapshot of the release named in `CURVERCORE_REF`, plus what is
specific to a deployment. A test and a CI check keep the copies identical to the release.

| File | Contents | Source |
|---|---|---|
| `10_core_schema.sql` | projects and access keys, raw assay tables (`xmap_*`), annotations, the curve registry (`curve_lookup`), source aliases, the settings-cascade functions, the `*_for_fit` views and the triggers and sequences they need | curveRcore `core_schema.sql`, byte for byte |
| `20_calib_schema.sql` | the `calib_*` results tables, the stored fit diagnostics and the card library, `control_reference`, `schema_version`, the ledger `schema_migrations` and the schema help notes | curveRcore `calib_schema.sql`, byte for byte |
| `30_seed_settings.sql` | the settings catalog (`calib_settings_meta`) and the system-wide defaults | generated from production (catalog and system tier only) |
| `40_ispi_export.sql` | the `ispi_export` schema: read-only views other systems use to read I-SPI results (`model_qc`, `standard_curve`, `sample_qc`, the raw tables) and `check_access_key()`. **An add-on** for installations combined with the data portal; it is not part of curveRcore's schema and curveRcore's tools never look at it | written here |
| `CURVERCORE_REF` | the curveRcore release the two copies belong to | |
| `tools/fetch_schema.sh`, `tools/check_schema_files.sh` | move the copies to another release; check they equal the release | |
| `tools/grants_for_app_role.sql` | privileges for the role the applications connect with (not loaded automatically) | written here |
| `tests/` | `load_test.sh` and `smoke.sql` | |

[`MANIFEST.md`](MANIFEST.md) lists every object, who uses it, and what was left out on purpose.

## A new database

The numbered files run in name order into an empty database, in one session:

```sh
createdb immunoplex
cat db/[0-9][0-9]_*.sql | psql -v ON_ERROR_STOP=1 immunoplex
```

On Kubernetes, pipe the same files into the PostgreSQL pod:

```sh
cat db/[0-9][0-9]_*.sql | kubectl -n immunoplex exec -i deploy/postgresql -- \
  psql -v ON_ERROR_STOP=1 -U postgres immunoplex
```

The official `postgres` image also runs `*.sql` files from `/docker-entrypoint-initdb.d/` in
name order when it creates a new data directory, so mounting this folder there works too.
It runs **every** `*.sql` and `*.sh` file directly in the folder and ignores subfolders, which is why the
scripts and the grants file are in `tools/`, and why nothing else with those extensions may be added
next to the numbered files.

Nothing needs R. If you prefer to fetch the schema straight from curveRcore instead of using
the copies, download the two files and the checksums from the release, check them, and load
them in this order before `30_` and `40_`:

```sh
ref=$(cat db/CURVERCORE_REF)
for f in core_schema.sql calib_schema.sql SHA256SUMS; do
  curl -fsSLO "https://github.com/immunoplex/curveRcore/releases/download/$ref/$f"
done
grep -E ' \*?(core|calib)_schema\.sql$' SHA256SUMS | sha256sum -c -
psql -v ON_ERROR_STOP=1 -f core_schema.sql immunoplex
psql -v ON_ERROR_STOP=1 -f calib_schema.sql immunoplex
```

`30_seed_settings.sql` and `40_ispi_export.sql` can be re-run; they leave existing rows
alone. `40_ispi_export.sql` can also be loaded on its own into an existing database: it only
creates the `ispi_export` schema, its views and functions, multi-column planner statistics
on `xmap_sample` and `curve_lookup` (so per-experiment queries get a fast plan), and grants
them to the role `ispi_export_reader` when that exists. Loading the whole set twice changes
nothing (`tests/load_test.sh` checks that).

### The role the applications connect with

The tables are owned by the role that loaded them. If the applications connect as another
role, run, as the owner, after the numbered files:

```sh
psql -v ON_ERROR_STOP=1 -v app_role=ispi_app -f db/tools/grants_for_app_role.sql immunoplex
```

It gives that role the privileges the applications need on both schemas and on objects
created later, and read-only access to the schema ledger (`schema_migrations`), which only a
person or a generated migration writes.

## An existing database

Do **not** load these files into a database that already has data. An existing database is
brought to the schema of a curveRcore release by a script that a person reads and runs.
curveRcore writes the script; nothing in R changes the database.

1. Take a backup.
2. Install curveRcore at the release (R, `remotes::install_github("immunoplex/curveRcore@<tag>")`,
   plus the `DBI` and `RPostgres` packages) and find its `inst/scripts/generate_migration.sh`.
3. Run it with read access to the database and the right to create a scratch database **on
   the same server** (the scratch database is built from the snapshot and removed again):

   ```sh
   PGHOST=... PGUSER=... generate_migration.sh <database> migration.sql
   ```

4. **Read `migration.sql`.** Its header says what it does. Everything additive is in one
   transaction; anything that could lose data is a commented `REVIEW` block you decide; objects
   in the database that the snapshot does not have are only reported, never dropped. It starts
   by checking that the database still has the structure the script was made for.
5. Run it as the owner of the tables:
   `psql -v ON_ERROR_STOP=1 -f migration.sql <database>`. It is one transaction: all of it
   applies or none of it does. It records itself in `schema_migrations` and the new version in
   `schema_version`.
6. If the application connects as a separate role, run `tools/grants_for_app_role.sql` again so the
   new tables are covered.

`schema_status(con)`, `schema_drift(con, scratch_con)` and `check_schema(con)` in curveRcore
read the state of a database afterwards. The older numbered migrations of i-spi-compute are
history, kept in curveRcore's `inst/sql/history/`; they are not a way to build or upgrade a
database.

## Testing

`tests/load_test.sh` creates a throwaway PostgreSQL cluster, loads the files **twice** and
runs `tests/smoke.sql`:
- the second load changes nothing (the dump after the first and the second load is identical);
- a new project gets an access key;
- a new curve gets its multiplate group;
- every view the app and worker read can be queried;
- the settings cascade returns the system defaults;
- `schema_version` reads the version the snapshot records, the ledger has its load row, and
  the ten tables added in schema 0.9 exist.

```sh
db/tests/load_test.sh /usr/lib/postgresql/16/bin    # directory holding initdb, pg_ctl, psql
```

With `DUMP_TO=<file>` it also writes the loaded schema as a `pg_dump`.

`tools/check_schema_files.sh` checks that the two copies are exactly the files of the release in
`CURVERCORE_REF` (it downloads only the checksums). CI runs both.

## Updating

- **curveRcore releases a new schema:** run `db/tools/fetch_schema.sh <new tag>` (downloads and
  checks the release's two files and replaces the copies and `CURVERCORE_REF`), run
  `db/tests/load_test.sh`, read `git diff --stat db/`, update `MANIFEST.md` if objects the
  applications use changed, and commit. Existing databases are brought to the new schema with
  a generated migration (above), not by this folder. Do not edit the two copies by hand; the
  check fails if they differ from the release.
- **The settings change:** `30_seed_settings.sql` is generated from production (catalog and
  system tier only); a new setting gets its rows in curveRcore's history and here.
- **A change to the schema itself** is made in curveRcore (its snapshot is the single source),
  tested and released there.
