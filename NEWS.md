# ispideployment (development)

* **The templates deploy I-SPI 1.12.3 and i-spi-compute 1.8.3.** `i-spi.yml` (I-SPI `1.3.3` to `1.12.3`),
  `i-spi-compute.yml` and `i-spi-compute-sim.yml` (`1.2.0` to `1.8.3`; worker image: curveRcore 0.15.1,
  curveRfreq 0.6.2, curveRbayes 0.9.2, curveRweights 0.3.1, CmdStan 2.40.0) and `local/docker-compose.yml`
  (the same tags, as the manifest check requires). Compared with the live manifests, the templates differ
  only in deployment values (hostnames, secrets, namespace, pull policy, worker sizing); the compute
  manifests set the same variables, and I-SPI 1.12.3 adds **no required variable**. New optional switch,
  documented in `i-spi.yml` and the configuration article: `ISPI_ENABLE_PATTERN_CARDS` (off when unset).
* **`db/30_seed_settings.sql`: twelve settings that production had and a new database did not.** The low-end
  calibrator rule (7 settings), the Bayesian group-scale rule (2) and the prior-based sample estimates (3),
  copied unchanged from curveRcore's `inst/sql/history` 015, 016 and 017. A new database now has 49 catalog rows
  and 46 system defaults; a row-by-row comparison of the catalog and the system tier with the production
  database found no difference. Re-running the file adds missing settings to an existing database and leaves
  every existing row alone.
* **Upgrading:** a new section for I-SPI 1.3.3 and i-spi-compute 1.2.0 to I-SPI 1.12.3 and i-spi-compute 1.8.3
  (backup; the generated migration; `30_seed_settings.sql` for the new settings; compute, then I-SPI; what to
  check). **The end-to-end test** now waits for the schema version that the snapshot in `db/` records instead of
  a fixed `0.7.1` (its old check passed whenever the table existed). The overview, configuration, air-gapped,
  local README and README pages show the new versions.

* **`db/`: the schema now comes from curveRcore.** curveRcore 0.15.0 made the database schema a
  tested snapshot in two files (`core_schema.sql`, then `calib_schema.sql`) released with a
  `SHA256SUMS` file, and a generated migration for existing databases. `db/` holds exact copies of
  the snapshot of the release named in the new `db/CURVERCORE_REF` (v0.15.2, calib schema 0.9.1) as
  `10_core_schema.sql` and `20_calib_schema.sql`. **Removed:** `00_schemas.sql`, `10_ispi_core.sql`,
  `15_fresh_install.sql` (the snapshot creates the schemas and has the new-database check,
  `project_id > 0`), the old `20_calib_schema.sql` (a copy of 0.7.1), and `tools/extract_core_ddl.py`
  and `tools/compare_schema.py` (curveRcore's drift test replaces them). **Added:**
  `tools/fetch_schema.sh` (moves the copies to another release, checking the release's checksums),
  `tools/check_schema_files.sh` (CI: the copies equal the release), and `tools/grants_for_app_role.sql` (the
  privileges for the role the applications connect with, including read-only access to the ledger).
  The numbered files still run in name order in one session (`cat db/[0-9][0-9]_*.sql | psql`), so
  `docker-entrypoint-initdb.d`, the Kubernetes install and the local stack are unchanged.
  `30_seed_settings.sql` and `40_ispi_export.sql` are unchanged; `ispi_export` stays an add-on
  outside curveRcore's tools.
* **`db/README.md`:** a new database (the load, the optional fetch from the release, the role), an
  existing database (backup, `generate_migration.sh`, read the script, run it as the table owner,
  grants), testing and updating. **`db/tests/load_test.sh`** now loads the set twice and requires
  the second load to change nothing; **`smoke.sql`** checks the version the snapshot records, the
  ledger row and the ten tables of schema 0.9. **Upgrading** says to migrate an existing database
  with a generated script instead of the numbered migrations of i-spi-compute, which moved to
  curveRcore's `inst/sql/history/`. **`MANIFEST.md`:** new file names, the ten new tables, and a
  rewritten "Differences from production".
* A new database now has calib schema 0.9.1 (new tables that the current applications do not yet use,
  and all of curveRcore's schema fixes). The images the templates pin are unchanged; the end-to-end
  job runs the pinned worker against the new schema.

* **Docs, Compute tiers:** a new "Adding a further tier" section with the full
  steps for a third tier (manifest, worker sizing and node placement, I-SPI
  variables, ingress and Traefik strip-prefix middleware including the
  `subPath` restart, health check) and a worked example of sharing one large
  re-fit between two tiers (one tier per experiment, hook handling `mask`,
  Bayesian precision resolution 3000).

* **`db/30_seed_settings.sql`:** the hook (prozone) settings, the same rows as
  i-spi-compute migration 014: `hook_handling` (system default `mask`; choices
  `none`, `correct`, `mask`), `hook_mask_sd` (1) and `hook_mask_max_levels`
  (0 = no cap), with their catalog rows. Used by i-spi-compute 1.4.0
  (curveRcore 0.9.0). A fresh install has no stored fits, so the migration's
  per-study pins are not needed here. The legacy `apply_prozone` stays; the
  i-spi-compute images pinned here (1.2.0) still read only `apply_prozone`
  until 1.4.0 is pinned.

* **`db/30_seed_settings.sql`:** the `noise_model` setting (system default
  `constant`; choices `constant`, `add_prop`) and its catalog row, the same rows
  as i-spi-compute migration 013. Used by i-spi-compute 1.3.0 (curveRfreq and
  curveRbayes 0.6.0) and offered in I-SPI from the release after 1.3.5. The
  image tags stay at I-SPI 1.3.3 / i-spi-compute 1.2.0 until those releases
  are pinned here; an existing database gets the rows from migration 013.

# ispideployment 2.1.0

* **Images:** I-SPI `1.3.3` (from `1.1.1`), i-spi-compute API and worker `1.2.0`
  (from `1.1.1`; curveRcore 0.7.1, curveRweights 0.3.1, curveRfreq and
  curveRbayes 0.5.2, CmdStan 2.40.0).
* **`db/`:** calib schema `0.7.1` (`20_calib_schema.sql` copied from curveRcore
  v0.7.1): `calib_weights_fit` gains `fit_options` and six fit diagnostics. An
  existing database needs i-spi-compute migration 012 before the 1.2.0 worker
  starts; see
  [Upgrading](https://immunoplex.github.io/i-spi-deployment/articles/upgrading.html).
* **I-SPI environment:** the database settings are `DB_NAME`, `DB_HOST`,
  `DB_PORT`, `DB_USER`, `DB_PASSWORD` (the names the worker uses) in
  `i-spi.yml` and the local stack. I-SPI 1.3.3 still reads the old `db`,
  `db_host`, `db_port`, `db_userid_x`, `db_pwd_x` when the new names are unset.
  New optional `ISPI_ENABLE_ADDITIVE_WEIGHTS`.
* **Checks:** the end-to-end test waits for calib schema `0.7.1`.

# ispideployment 2.0.0

First versioned release of this repository. It replaces the earlier layout
(database dumps, batch calculator, separate README guides) with:

* **Images pinned:** I-SPI `1.1.1`, i-spi-compute API and worker `1.1.1`
  (curveRcore 0.7.0, curveRfreq 0.5.2, curveRbayes 0.5.2, curveRweights 0.3.0,
  CmdStan 2.40.0), Redis `7.4`, PostgreSQL `17.2` in the cluster
  manifest and `16` in the local stack.
* **`db/`:** a curated schema for a new, empty database (calib schema 0.7.0)
  with seeded settings, instead of `pg_dump` files. `db/MANIFEST.md` lists every
  object and where it comes from.
* **`k8s-manifests/`:** public templates with placeholders and no secrets.
  I-SPI reaches i-spi-compute inside the cluster. An optional second compute
  tier is in `i-spi-compute-sim.yml`. The batch calculator is removed.
* **`local/`:** a Docker Compose stack (PostgreSQL, Dex, Redis, i-spi-compute,
  I-SPI) that runs on one machine.
* **`tests/` and CI:** the schema loads into an empty PostgreSQL, the
  manifests and Compose file are checked for pinned and consistent versions,
  and an end-to-end run fits a curve through the local stack.
* **Documentation site** built with pkgdown: overview, local, cluster,
  cloud (provider-neutral) and air-gapped installs, configuration, database
  schema, upgrading, and checks.

i-spi-compute 1.1.1 fixes a 1.1.0 worker bug: Bayesian fits saved without
posterior draws (the default) stored no back-calculated standard or control
estimates. See [Upgrading](https://immunoplex.github.io/i-spi-deployment/articles/upgrading.html)
for how to fill them in for fits made on 1.1.0.
