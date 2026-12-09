# Database schema

The folder
[`db/`](https://github.com/immunoplex/i-spi-deployment/tree/main/db)
creates the complete schema in an empty database: tables, views,
functions, triggers, and the default settings. An existing database is
upgraded with i-spi-compute’s migrations instead; see
[Upgrading](https://immunoplex.github.io/i-spi-deployment/articles/upgrading.md).

Everything a new, empty PostgreSQL database needs to run I-SPI and
i-spi-compute: the tables, views, functions, triggers and sequences, and
the default settings. No project or assay data.

**The schema is owned by
[curveRcore](https://github.com/immunoplex/curveRcore), not by this
folder.** curveRcore releases it as a tested snapshot in two files,
`core_schema.sql` and `calib_schema.sql` (both required, core first),
with a `SHA256SUMS` file. This folder holds exact copies of the snapshot
of the release named in `CURVERCORE_REF`, plus what is specific to a
deployment. A test and a CI check keep the copies identical to the
release.

| File | Contents | Source |
|----|----|----|
| `10_core_schema.sql` | projects and access keys, raw assay tables (`xmap_*`), annotations, the curve registry (`curve_lookup`), source aliases, the settings-cascade functions, the `*_for_fit` views and the triggers and sequences they need | curveRcore `core_schema.sql`, byte for byte |
| `20_calib_schema.sql` | the `calib_*` results tables, the stored fit diagnostics and the card library, `control_reference`, `schema_version`, the ledger `schema_migrations` and the schema help notes | curveRcore `calib_schema.sql`, byte for byte |
| `30_seed_settings.sql` | the settings catalog (`calib_settings_meta`) and the system-wide defaults | generated from production (catalog and system tier only) |
| `40_ispi_export.sql` | the `ispi_export` schema: read-only views other systems use to read I-SPI results (`model_qc`, `standard_curve`, `sample_qc`, the raw tables) and `check_access_key()`. **An add-on** for installations combined with the data portal; it is not part of curveRcore’s schema and curveRcore’s tools never look at it | written here |
| `CURVERCORE_REF` | the curveRcore release the two copies belong to |  |
| `tools/fetch_schema.sh`, `tools/check_schema_files.sh` | move the copies to another release; check they equal the release |  |
| `tools/grants_for_app_role.sql` | privileges for the role the applications connect with (not loaded automatically) | written here |
| `tests/` | `load_test.sh` and `smoke.sql` |  |

[`MANIFEST.md`](https://github.com/immunoplex/i-spi-deployment/blob/main/db/MANIFEST.md)
lists every object, who uses it, and what was left out on purpose.

## A new database

The numbered files run in name order into an empty database, in one
session:

``` sh
createdb immunoplex
cat db/[0-9][0-9]_*.sql | psql -v ON_ERROR_STOP=1 immunoplex
```

On Kubernetes, pipe the same files into the PostgreSQL pod:

``` sh
cat db/[0-9][0-9]_*.sql | kubectl -n immunoplex exec -i deploy/postgresql -- \
  psql -v ON_ERROR_STOP=1 -U postgres immunoplex
```

The official `postgres` image also runs `*.sql` files from
`/docker-entrypoint-initdb.d/` in name order when it creates a new data
directory, so mounting this folder there works too. It runs **every**
`*.sql` and `*.sh` file directly in the folder and ignores subfolders,
which is why the scripts and the grants file are in `tools/`, and why
nothing else with those extensions may be added next to the numbered
files.

Nothing needs R. If you prefer to fetch the schema straight from
curveRcore instead of using the copies, download the two files and the
checksums from the release, check them, and load them in this order
before `30_` and `40_`:

``` sh
ref=$(cat db/CURVERCORE_REF)
for f in core_schema.sql calib_schema.sql SHA256SUMS; do
  curl -fsSLO "https://github.com/immunoplex/curveRcore/releases/download/$ref/$f"
done
grep -E ' \*?(core|calib)_schema\.sql$' SHA256SUMS | sha256sum -c -
psql -v ON_ERROR_STOP=1 -f core_schema.sql immunoplex
psql -v ON_ERROR_STOP=1 -f calib_schema.sql immunoplex
```

`30_seed_settings.sql` and `40_ispi_export.sql` can be re-run; they
leave existing rows alone. `40_ispi_export.sql` can also be loaded on
its own into an existing database: it only creates the `ispi_export`
schema, its views and functions, multi-column planner statistics on
`xmap_sample` and `curve_lookup` (so per-experiment queries get a fast
plan), and grants them to the role `ispi_export_reader` when that
exists. Loading the whole set twice changes nothing
(`tests/load_test.sh` checks that).

### The role the applications connect with

The tables are owned by the role that loaded them. If the applications
connect as another role, run, as the owner, after the numbered files:

``` sh
psql -v ON_ERROR_STOP=1 -v app_role=ispi_app -f db/tools/grants_for_app_role.sql immunoplex
```

It gives that role the privileges the applications need on both schemas
and on objects created later, and read-only access to the schema ledger
(`schema_migrations`), which only a person or a generated migration
writes.

## An existing database

Do **not** load these files into a database that already has data. An
existing database is brought to the schema of a curveRcore release by a
script that a person reads and runs. curveRcore writes the script;
nothing in R changes the database.

1.  Take a backup.

2.  Install curveRcore at the release (R,
    `remotes::install_github("immunoplex/curveRcore@<tag>")`, plus the
    `DBI` and `RPostgres` packages) and find its
    `inst/scripts/generate_migration.sh`.

3.  Run it with read access to the database and the right to create a
    scratch database **on the same server** (the scratch database is
    built from the snapshot and removed again):

    ``` sh
    PGHOST=... PGUSER=... generate_migration.sh <database> migration.sql
    ```

4.  **Read `migration.sql`.** Its header says what it does. Everything
    additive is in one transaction; anything that could lose data is a
    commented `REVIEW` block you decide; objects in the database that
    the snapshot does not have are only reported, never dropped. It
    starts by checking that the database still has the structure the
    script was made for.

5.  Run it as the owner of the tables:
    `psql -v ON_ERROR_STOP=1 -f migration.sql <database>`. It is one
    transaction: all of it applies or none of it does. It records itself
    in `schema_migrations` and the new version in `schema_version`.

6.  If the application connects as a separate role, run
    `tools/grants_for_app_role.sql` again so the new tables are covered.

`schema_status(con)`, `schema_drift(con, scratch_con)` and
`check_schema(con)` in curveRcore read the state of a database
afterwards. The older numbered migrations of i-spi-compute are history,
kept in curveRcore’s `inst/sql/history/`; they are not a way to build or
upgrade a database.

## Testing

`tests/load_test.sh` creates a throwaway PostgreSQL cluster, loads the
files **twice** and runs `tests/smoke.sql`: - the second load changes
nothing (the dump after the first and the second load is identical); - a
new project gets an access key; - a new curve gets its multiplate
group; - every view the app and worker read can be queried; - the
settings cascade returns the system defaults; - `schema_version` reads
the version the snapshot records, the ledger has its load row, and the
ten tables added in schema 0.9 exist.

``` sh
db/tests/load_test.sh /usr/lib/postgresql/16/bin    # directory holding initdb, pg_ctl, psql
```

With `DUMP_TO=<file>` it also writes the loaded schema as a `pg_dump`.

`tools/check_schema_files.sh` checks that the two copies are exactly the
files of the release in `CURVERCORE_REF` (it downloads only the
checksums). CI runs both.

## Updating

- **curveRcore releases a new schema:** run
  `db/tools/fetch_schema.sh <new tag>` (downloads and checks the
  release’s two files and replaces the copies and `CURVERCORE_REF`), run
  `db/tests/load_test.sh`, read `git diff --stat db/`, update
  `MANIFEST.md` if objects the applications use changed, and commit.
  Existing databases are brought to the new schema with a generated
  migration (above), not by this folder. Do not edit the two copies by
  hand; the check fails if they differ from the release.
- **The settings change:** `30_seed_settings.sql` is generated from
  production (catalog and system tier only); a new setting gets its rows
  in curveRcore’s history and here.
- **A change to the schema itself** is made in curveRcore (its snapshot
  is the single source), tested and released there.

## Manifest

What the files in `db/` create, who uses each object, and what was left
out. Checked against I-SPI 1.1.0 and i-spi-compute 1.1.0 (2026-11-19);
I-SPI 1.1.1 and i-spi-compute 1.1.1 change no database objects.
`40_ispi_export.sql` added 2026-11-23 (I-SPI 1.3.0). Updated 2026-11-26
for I-SPI 1.3.3 and i-spi-compute 1.2.0: calib schema 0.7.1 (curveRcore
v0.7.1 adds columns to `calib_weights_fit`, the same as i-spi-compute
migration 012); I-SPI 1.2.0 to 1.3.3 add no database objects.

**From curveRcore 0.15.0 the schema files are curveRcore’s**
(`10_core_schema.sql`, `20_calib_schema.sql` are copies of its snapshot,
pinned in `CURVERCORE_REF`); this file keeps saying which application
uses which object and what was left out on purpose. The statements below
about versions are the history of the earlier file set; the objects
themselves are unchanged unless a section says otherwise.

- **A** is the I-SPI app (`immunoplex/i-spi`, `src/`).
- **W** is the i-spi-compute worker. The compute API itself does not
  touch the database.
- An object counts as used only if code the app or worker actually runs
  reaches it. A function that mentions a table but is never called does
  not count.

### Created

#### `madi_lumi_users` (10_core_schema.sql)

| Object | Kind | Used by |
|----|----|----|
| `projects` | table | A: user management, project picker |
| `project_users` | table | A: project membership |
| `project_access_keys` | table | A: joins projects to their access key |
| `public.add_project_access_key()` + trigger `after_project_insert` | function, trigger | creates the access key when a project is inserted |

#### `madi_results`: raw data and registry (10_core_schema.sql)

| Object | Kind | Used by |
|----|----|----|
| `xmap_header`, `xmap_standard`, `xmap_control`, `xmap_buffer`, `xmap_sample` | tables | A: import, Data tab, plate views; W via the `*_for_fit` views |
| `xmap_antigen_family` | table | A: import, study clone/delete |
| `xmap_planned_visit` | table | A: import (planned visits are written inside the import transaction) |
| `xmap_users` | table | A: workspace per user |
| `annotation_analyte`, `annotation_level`, `annotation_order` | tables | A: annotations, bundles |
| `curve_lookup` | table | A and W: the curve registry every result row joins to |
| `madi_multiplate_group_id()`, `trg_set_multiplate_group_id()` + trigger | functions, trigger | set `curve_lookup.multiplate_group_id` on insert; W groups fits by it |
| `curve_lookup_unmasked` | view | A: curve reads, source-alias review |
| `source_alias` | table | A: source-name editor, curve comparison |
| `calib_recalc_flag` | table | A: deferred recompute after unmasking. A creates it itself if missing; it is created here so the app does not need CREATE rights on the schema |
| `sample_for_fit`, `standard_for_fit`, `blank_for_fit` | views | W: the points each fit uses |
| `control_for_fit` | view | W: the control wells estimated after each fit; A: Replicate Linearity |
| `calib_settings_candidates()`, `resolve_settings()`, `resolve_settings_batch()` | functions | A: settings cascade; W: settings for each curve |

#### `madi_results`: results and settings (20_calib_schema.sql, curveRcore 0.15.2, calib schema 0.9.1)

`calib_run`, `calib_fit`, `calib_param`, `calib_gate`, `calib_grid`,
`calib_samples`, `calib_standards`, `calib_controls`, `calib_blanks`,
`calib_diagnostics`, `calib_loo`, `calib_fit_diag`, `calib_hyperparam`,
`calib_draws`, `calib_weights`, `calib_weights_fit`,
`control_reference`, the view `calib_controls_qc`, `calib_settings`,
`calib_settings_meta`, `calib_settings_migration_log`,
`calib_settings_studycfg_log`, `schema_version`.

W writes the results and A reads them. The two `calib_settings_*_log`
tables are not used at run time; they come with the curveRcore contract.

Schema 0.9 adds ten tables that the current applications do not yet read
or write: `calib_diag_run`, `calib_diag_unit`, `calib_diag_unit_curve`,
`calib_diag_pattern`, `calib_diag_finding` (stored fit diagnostics and
pattern results), `calib_diag_rules`, `calib_diag_card`,
`calib_diag_topic` (the card library, per rule version),
`schema_migrations` (the ledger of snapshot loads and applied generated
migrations) and `calib_schema_help` (notes on the tables and columns).
They come with curveRcore’s contract (`calib_contract()`); see its
`calib_diag_SPEC.md`.

#### Data (30_seed_settings.sql)

- **`calib_settings_meta`:** 33 settings with group, label, type,
  control and description.
- **`calib_settings` with `project_id = -1`:** the 30 system-wide
  defaults.

No project, study or user data.

#### `ispi_export` (40_ispi_export.sql)

The read-only interface for systems outside I-SPI (first: the MADI Data
Portal’s I-SPI migration). Consumers get access to this schema only.

| Object | Kind | Used by |
|----|----|----|
| `model_qc` | view | best fit per curve and method (frequentist and Bayesian): parameters, LOQ/LOD/MDC/RDL, inflection, fit statistics. Columns 1-39 keep the names of the retired `get_model_qc_data()` |
| `standard_curve` | view | standard-curve parameters per curve and method; replaces reads of the retired `best_glance_all` |
| `sample_qc` | view | sample estimates per well, curve and method, with the raw well data; columns 1-20 keep the names of the retired `get_sample_qc_data()`. Gate classes from `censor_class`, else the curve limits, else `pcov_gate_class` (`gate_class_basis` says which) |
| `xmap_header`, `xmap_sample`, `xmap_control`, `xmap_buffer`, `xmap_standard`, `xmap_planned_visit` (+ `xmap_subjects`, `xmap_sample_timing` where those legacy tables exist) | views | the raw tables, unchanged |
| `check_access_key(project_id, key)` | function (owner’s rights) | validates a project access key without exposing `project_access_keys` |
| `model_y()`, `model_dydx()`, `safe_exp()`, `safe_pow()` | functions | the curve models used by `model_qc`; match curveRcore to 1e-14 |
| `madi_results.xmap_sample_experiment_stats`, `madi_results.curve_lookup_experiment_stats` | extended statistics (dependencies, ndistinct) on project, study, experiment | planner estimates for per-experiment reads of `sample_qc`; without them a large experiment takes 18-35 s instead of about 1 s |

### Left out

These exist in the production database but nothing in I-SPI 1.1 or
i-spi-compute 1.1 uses them.

| Objects | Why |
|----|----|
| `best_glance_all`, `best_plate_all`, `best_pred_all`, `best_sample_se_all`, `best_standard_all`, `best_tidy_all` | results of the retired batch calculator; replaced by `calib_*` |
| `bayes_cdan_grid`, `bayes_curve_grid`, `bayes_curves`, `bayes_ensemble`, `bayes_pareto_k`, `bayes_samples`, `bayes_job_audit` | the earlier Bayesian pipeline; replaced by `calib_*` |
| `freq_*` | an earlier frequentist pipeline |
| `xmap_standard_fits`, `xmap_standard_fit_tab`, `xmap_standard_preds`, `xmap_standard_stor`, `xmap_profile`, `xmap_subjects`, `xmap_sample_timing`, `xmap_arm_reference` | no code reads them |
| `xmap_study_config`, `xmap_dilution_analysis`, `xmap_dilution_parameters` | optional: study clone/delete include them when present and skip them otherwise. Study settings live in the settings cascade |
| `antigen_feature_settings` (view), `antigen_feature_settings_static_backup` | superseded by the settings cascade |
| `header_unmasked`, `standard_unmasked`, `control_unmasked`, `sample_unmasked`, `blank_unmasked`, `curve_lookup_canon` | unused views |
| `madi_lumi_users.users` | unused |
| schema `madi_lumi_reader_outliers` | the outlier module was retired from the app |
| schema `madi_vendor_export` | written by a process outside I-SPI and i-spi-compute |
| `db_*`, `mbaa_samples`, `tmp_*`, `dev_curves`, `public._dev_curves` | scratch tables |
| procedures `database_control_samples`, `database_std_curves`, `db_control_results`, `mbaa_for_database`; functions `get_job_status*`, `get_freq_status`, `get_model_qc_data`, `get_sample_qc_data`, `*antigen_slash*`, `public.clean_plate_id`, `public.count_study_accession_rows`, `public.delete_study_accession_rows` | not called |
| ImmPort reference data (`madi_dat`, `lk_*`; the old `dataportal.sql.gz`) | I-SPI does not read it |

### Differences from production

curveRcore’s `schema_drift()` compares a database with the snapshot
object by object; the first comparison with the production database (a
schema-only copy, kept outside git) and the generated migration that
followed are described in curveRcore’s NEWS (0.15.0 to 0.15.2). What
remains different, on purpose:

| Object | Difference |
|----|----|
| `curve_lookup` | **Intended.** The check `curve_lookup_real_project_chk` reads `project_id > 0` instead of production’s `project_id >= 16`. A new database numbers its projects from 1. The generator lists it as an allowed difference and never changes it. |
| the retired objects (see **Left out**) | In production, not in the snapshot; the generator reports them and never drops them. |
| `calib_settings`, `calib_settings_meta` | PostgreSQL 14 (production) and 16 write the text of their `param_data_type` check differently; the definitions are the same. |

Earlier differences are gone: the four checks of `calib_samples` and
`calib_draws` are named as production names them (`*_chk`), and
`calib_samples.agroup` is `varchar(128)` as in production.
