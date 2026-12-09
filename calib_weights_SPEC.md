# calib_weights / calib_weights_fit: integrated precision-weight storage (0.6.0)

> **Since curveRcore 0.15.0** the schema is a tested snapshot in two
> files, `inst/sql/core_schema.sql` then `inst/sql/calib_schema.sql`,
> and existing databases reach it through a generated migration
> ([`schema_migration_sql()`](https://immunoplex.github.io/curveRcore/reference/schema_migration_sql.md));
> the numbered i-spi-compute migrations are history in
> `inst/sql/history/`. This document records the design of the release
> named in its title.

**Goal.** Store precision weights from more than one weighting model in
the existing two tables, so users download one bundle with one set of
weights, and add the fields the additive measurement-error model needs.
Nothing about the sample hierarchy changes.

**Ownership.** The schema is defined here (`inst/sql/calib_schema.sql`,
mirrored by
[`weights_contract()`](https://immunoplex.github.io/curveRcore/reference/weights_contract.md));
curveRweights produces the values; the i-spi-compute worker writes them;
I-SPI reads them. A test keeps the DDL and
[`weights_contract()`](https://immunoplex.github.io/curveRcore/reference/weights_contract.md)
in sync.

## Decisions

1.  **Keys unchanged.** `calib_weights`: (curve_id, method, sampleid,
    patientid, timeperiod, dilution), the same sample hierarchy as
    `calib_samples`. `calib_weights_fit`: (multiplate_group_id, method).
2.  **One weight set per (sample, method).** `model` is an ordinary
    column, not part of the key. Re-running with another model replaces
    the set (the workers already delete by key then insert). A
    side-by-side store can be added later by adding `model` to the keys
    without disturbing readers.
3.  **`sigma`, `w`, `w_norm` mean the same in every model**: total SD,
    inverse-variance weight, mean-1 weight under the fitted model.
    Consumers of those columns are model-agnostic.
4.  **New columns are nullable**, NULL = does not apply to the model
    that wrote the row, except `model` (NOT NULL DEFAULT
    ‘multiplicative’: what every pre-0.6.0 row used). Pre-0.6.0 rows
    therefore remain valid and unchanged.
5.  **No CHECK on `model`** (family convention);
    [`validate_weights_table()`](https://immunoplex.github.io/curveRcore/reference/validate_weights_table.md)
    enforces it before writing. `censor_type` carries the same CHECK as
    `calib_samples`.
6.  **Not added:** a foreign key from `calib_weights` to
    `calib_samples`. It would guarantee identical samples but
    cascade-delete weights when a curve is recalibrated, a behaviour
    change; decide separately.

## Added columns (0.6.0)

`calib_weights`: model, weights_pkg_version, v_meas, tau2, reliability,
reliability_lo, reliability_hi, censor_type, bound. `calib_weights_fit`:
model, weights_pkg_version, tau, tau_lo, tau_hi, kappa, kappa_lo,
kappa_hi, reliability, reliability_lo, reliability_hi, fix_beta1,
n_censored, identifiability. Per-column meaning:
[`weights_contract()`](https://immunoplex.github.io/curveRcore/reference/weights_contract.md).

## Row semantics

- **multiplicative**: sigma = phi \* se^beta1. Fills phi, beta1 (+
  intervals). tau, kappa, reliability, v_meas, tau2, censor_type, bound
  stay NULL.
- **additive**: sigma^2 = tau2 + v_meas, v_meas = kappa^2 \* se^(2
  beta1). Fills tau, kappa, reliability, fix_beta1, n_censored,
  identifiability; beta1 = 1 when fixed (CI NULL); phi, phi_lo, phi_hi
  NULL. Censored samples keep their row: censor_type and bound set,
  `w_norm` NULL (represented by the bound, not a weight).

## Applying

This is how the 0.6.0 release was applied; from 0.15.0 see the note at
the top. `inst/sql/calib_schema.sql` is idempotent: on an existing
database the `CREATE`s skip and the
`ALTER TABLE ... ADD COLUMN IF NOT EXISTS` blocks add the columns; on a
new database the result has the identical column order (checked on a
scratch PostgreSQL 16: upgraded and new layouts identical, a second load
a no-op). i-spi-compute migration 010, now
`inst/sql/history/010_calib_weights_model.sql`, is the same two `ALTER`
statements. An existing database now reaches the snapshot through the
script
[`schema_migration_sql()`](https://immunoplex.github.io/curveRcore/reference/schema_migration_sql.md)
writes, not by loading the file.
