# Data scripts

Reviewed scripts that change **data**, not structure, kept with the release they belong to.
The schema snapshot (`../core_schema.sql`, `../calib_schema.sql`) and the generated migration
never insert or change rows other than their own ledger and version rows; a backfill or a
change to reference data is a script here, read by a person and run with `psql`.

| File | What it does |
|---|---|
| `legacy_calib_settings_seed_new_params.sql` | Registers the settings `persist_draws` and `bayes_single_plate` as system-wide defaults and describes them in `calib_settings_meta`. Moved here from `R/` in 0.15.0, where it was never part of the package's code. Idempotent. A new database already gets these rows from the settings seed in the deployment repository; run it only on a database that lacks them. |
| `0.16.0_drop_empty_diagnostics_tables.sql` | Drops the five stored-diagnostics tables of the 0.9.x shape (keyed by fit unit) so that the generated migration can create the 0.10.0 shape (keyed by curve and method). Refuses to run if any of them holds a row. Run it **before** the generated script. Idempotent. |

Rules for a script in this folder:

* Name it `<release>_<what>.sql`, with the curveRcore release that introduced it.
* Make it idempotent, so a second run changes nothing.
* Say in its header what it changes, who should run it, and how to check the result.
* A generated migration points to the matching script in a REVIEW block when it finds a
  difference that only a data change can fix; it never runs one.
