-- ============================================================================
-- grants_for_app_role.sql -- give the role that I-SPI and i-spi-compute connect with the
-- privileges they need on the schema in db/.
--
-- NOT loaded with the numbered files (it needs a role name). Use it when the application
-- does not connect as the database owner or as a superuser:
--
--   psql -v ON_ERROR_STOP=1 -v app_role=ispi_app -f db/tools/grants_for_app_role.sql immunoplex
--
-- Run it as the owner of the tables (the role that loaded the schema), after the numbered
-- files. It is safe to run again. It grants:
--   * USAGE on the schemas madi_results and madi_lumi_users;
--   * SELECT, INSERT, UPDATE, DELETE on every table, and SELECT on every view, of those
--     schemas, except the ledger schema_migrations, which only a person or a generated
--     migration script writes (the role gets SELECT there);
--   * USAGE and SELECT on the sequences, and EXECUTE on the functions;
--   * the same on objects the owner creates LATER in these schemas (default privileges).
-- ============================================================================
\set ON_ERROR_STOP on
\if :{?app_role}
\else
  \echo 'set the role: psql -v app_role=<role> -f db/tools/grants_for_app_role.sql <database>'
  \quit
\endif

BEGIN;

GRANT USAGE ON SCHEMA madi_results, madi_lumi_users TO :"app_role";

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA madi_results TO :"app_role";
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA madi_lumi_users TO :"app_role";
-- the ledger is read-only for the application
REVOKE INSERT, UPDATE, DELETE ON madi_results.schema_migrations FROM :"app_role";

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA madi_results TO :"app_role";
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA madi_lumi_users TO :"app_role";
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA madi_results TO :"app_role";
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA madi_lumi_users TO :"app_role";

ALTER DEFAULT PRIVILEGES IN SCHEMA madi_results
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO :"app_role";
ALTER DEFAULT PRIVILEGES IN SCHEMA madi_results GRANT USAGE, SELECT ON SEQUENCES TO :"app_role";
ALTER DEFAULT PRIVILEGES IN SCHEMA madi_results GRANT EXECUTE ON FUNCTIONS TO :"app_role";
ALTER DEFAULT PRIVILEGES IN SCHEMA madi_lumi_users
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO :"app_role";
ALTER DEFAULT PRIVILEGES IN SCHEMA madi_lumi_users GRANT USAGE, SELECT ON SEQUENCES TO :"app_role";

COMMIT;
