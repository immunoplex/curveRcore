-- ============================================================================
-- 0.16.0_drop_empty_diagnostics_tables.sql
-- Contract change of curveRcore 0.16.0 (schema 0.10.0): the stored fit diagnostics are keyed by
-- curve_id and method, not by fit unit. The five tables of the 0.9.x shape are replaced by
-- calib_diag_run (new columns), calib_diag_curve, calib_diag_pattern, calib_diag_finding and
-- calib_diag_action. The generated migration never drops or rewrites a table, so this reviewed
-- script removes the old shape first.
--
-- WHO RUNS IT: the person applying the 0.16.0 schema migration, BEFORE the generated script.
-- WHAT IT CHANGES: drops calib_diag_unit_curve, calib_diag_unit, calib_diag_pattern,
--   calib_diag_finding and calib_diag_run, but ONLY if all of them are empty. If any holds a
--   row it stops with an error and changes nothing. (In production nothing has written to
--   them: the worker that will write them is not switched on yet.)
-- IDEMPOTENT: a table already gone is skipped; a second run changes nothing.
-- HOW TO CHECK: afterwards run the generated script (schema_migration_sql()); it creates the
--   five tables of the 0.10.0 shape. Then schema_drift() reports no difference.
-- The card library tables (calib_diag_rules, _card, _topic) are not touched.
-- ============================================================================
BEGIN;

DO $$
DECLARE
    t text;
    n bigint;
    total bigint := 0;
BEGIN
    FOREACH t IN ARRAY ARRAY['calib_diag_unit_curve', 'calib_diag_unit', 'calib_diag_pattern',
                             'calib_diag_finding', 'calib_diag_run']
    LOOP
        IF to_regclass('madi_results.' || t) IS NOT NULL THEN
            EXECUTE format('SELECT count(*) FROM madi_results.%I', t) INTO n;
            total := total + n;
        END IF;
    END LOOP;
    IF total > 0 THEN
        RAISE EXCEPTION 'the old diagnostics tables hold % row(s); nothing was dropped. Read the 0.16.0 NEWS before going on.', total;
    END IF;
END $$;

DROP TABLE IF EXISTS madi_results.calib_diag_unit_curve;
DROP TABLE IF EXISTS madi_results.calib_diag_pattern;
DROP TABLE IF EXISTS madi_results.calib_diag_finding;
DROP TABLE IF EXISTS madi_results.calib_diag_unit;
DROP TABLE IF EXISTS madi_results.calib_diag_run;

COMMIT;
