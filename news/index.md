# Changelog

## curveRcore 0.17.1

**Correction to 0.17.0 (schema 0.11.1): the key of `calib_diag_group`
also holds `fit_job_id`.** The 0.17.0 key was (`run_id`,
`multiplate_group_id`, `method`). A fit unit is a group *and a fit job*:
plates submitted in batches leave one group whose curves come from
several jobs, and each job’s fit is assessed on its own. Such a group
has two fit units for one method and could not be stored under the
0.17.0 key. (The six production experiments checked for 0.17.0 each had
one job per group and method, so the case did not show there; the
engine’s own test fixture has it.) The key is now (`run_id`,
`multiplate_group_id`, `method`, `fit_job_id`), `fit_job_id` is
required, and a curve finds its group row by its own `fit_job_id`
(`calib_diag_curve.fit_job_id`).

- No other table, grain or rule changes. `group_method` is still the one
  reviewed exception and the grain test still allows exactly one table
  at it; the test now checks the four key columns.
- **Migration.** 0.17.0 was never applied to a database: a database at
  0.10.0 or earlier gets the table from the generated script of this
  release in its final shape. A database that did apply 0.17.0 (none is
  known) would need `DROP TABLE madi_results.calib_diag_group` (it is
  empty: nothing writes it before `curveRpatterns` 0.3.0) before the
  generated script.
- The 0.17.0 tag and release stay as they are. `curveRpatterns` 0.3.0
  requires 0.17.1.

## curveRcore 0.17.0

**CONTRACT CHANGE (a reviewed exception to the basis rule).** In 0.16.0
every stored diagnostic was keyed by `curve_id` and `method`, and the
part shared by the curves fitted together was to be COPIED onto each
member curve. Measured on six experiments of two production projects,
that copy made one run about 340 MB (84% of it the repeated group part:
100 to 160 KB per curve on 15-plate groups, against 0.7 KB of the
curve’s own slice). The owner decided to store the shared part **once**,
keyed by the group.

- **New table `calib_diag_group`** (schema 0.11.0): one row per
  (`run_id`, `multiplate_group_id`, `method`), with `fit_job_id`,
  `n_curves` and `group_json`. It is deleted with its run. A curve finds
  its group through `curve_lookup.multiplate_group_id` and its `method`;
  `multiplate_group_id` is not a foreign key because `curve_lookup`
  holds one row per curve. Checked on production: every (group, method)
  among the best fits has exactly one fit job, no group spans
  experiments, and no curve lacks a group id.
- **`calib_diag_curve.detail_json` is the curve’s own slice only** (its
  description changes; no column changes). Every other diagnostics table
  is unchanged and keyed by `curve_id` and `method`.
- **[`calib_grain()`](https://immunoplex.github.io/curveRcore/reference/calib_grain.md)
  gains a grain, `group_method`, with exactly one table.**
  `test-grain_contract.R` fails if any other table takes that grain, if
  `calib_diag_group` gains a `curve_id` column, if it copies a
  `curve_lookup` column, or if the curve table carries the group id. The
  pinned digest changes in this commit. The earlier statement “nothing
  is stored at a broader grain” now reads “with one reviewed exception”.
- **[`validate_diag_table()`](https://immunoplex.github.io/curveRcore/reference/validate_diag_table.md)
  accepts `"group"`.**
- **Migration.** Additive: the generated script creates the table and
  its index; no data script is needed. Rehearsed from the 0.16.0
  snapshot: 11 executable statements, no REVIEW block,
  [`schema_drift()`](https://immunoplex.github.io/curveRcore/reference/schema_drift.md)
  reports nothing, and the fingerprint matches the snapshot.
- **The schema is 0.11.0.** The move of the older schema help notes
  (decision 38 of the pattern worker design note) shifts to 0.18.0.
- Only one stored run is kept per experiment (the worker prunes to the
  current run); this is a worker setting, not part of the contract.
  `curveRpatterns` writes the group rows from 0.3.0.

## curveRcore 0.16.0

**CONTRACT CHANGE.** The basis rule is now stated, declared for every
table and tested: **`curve_id` of `curve_lookup` is the basis of every
per-fit result.** A table that holds a result about a fit is keyed by
`curve_id` (and by `method` where a curve has more than one fit).
Nothing is stored at a broader grain, and nothing recreates
`curve_lookup` or copies its columns. Moving away from `curve_id` as the
basis is a major act: it needs a reviewed edit of the declaration, a
“Contract change” section in this file and a version number that marks
it.

- **[`calib_grain()`](https://immunoplex.github.io/curveRcore/reference/calib_grain.md)
  declares the grain of every table of the snapshot** (49 tables: 46 in
  `madi_results`, 3 in `madi_lumi_users`): `basis` (`curve_lookup`),
  `curve` (1), `curve_method` (18) or `exempt` (29, each with a stated
  reason). It also records whether the foreign key from `curve_id` to
  `curve_lookup` is declared. **Nine tables have a `curve_id` column and
  no foreign key in the snapshot** (`calib_param`, `calib_loo`,
  `calib_gate`, `calib_hyperparam`, `calib_draws`, `calib_fit_diag`,
  `calib_standards`, `calib_blanks`, `calib_recalc_flag`); they are
  recorded as `none today`. This is a record, not a decision to leave
  them so: adding the keys needs a check of the production data first
  and is a separate change.
- **A test guards the rule** (`test-grain_contract.R`, no database
  needed). It fails when a table of the snapshot has no declared grain;
  when a table declared per curve lacks `curve_id` (or `method`); when a
  table with a `curve_id` column is declared an exemption; when the
  foreign key differs from what is recorded; when a table copies a
  column of `curve_lookup` that is not recorded (`mask_reason` and
  `source` on three older tables are recorded); and when the declaration
  changes without its pinned digest changing in the same commit.
- **The stored fit diagnostics are reshaped to the basis (schema
  0.10.0).** Every result table is keyed by (`run_id`, `curve_id`,
  `method`), with a foreign key to `curve_lookup` and to the run.
  `calib_diag_unit` and `calib_diag_unit_curve` (keyed by fit unit, the
  latter a copy of five columns of `curve_lookup`) are **removed**. New:
  `calib_diag_curve` (one row per evaluated curve and method, with the
  curve’s detail) and `calib_diag_action` (the experiment’s strategy,
  per curve). `calib_diag_pattern` and `calib_diag_finding` gain
  `curve_id`, `method` and `basis` (`curve`, `fit group` or
  `experiment`): a fact that belongs to a whole fit group or the
  experiment is copied onto each member curve and says so.
  `calib_diag_run` stays as the header, metadata only; it loses
  `n_units` and `strategy_json` and gains four stamps for readers to
  judge staleness: `fits_latest_at`, `fits_row_count`,
  `settings_latest_at`, `settings_row_count`.
  [`validate_diag_table()`](https://immunoplex.github.io/curveRcore/reference/validate_diag_table.md)
  takes the new table names and checks `method` and `basis`.
- **Migration.** The five old diagnostics tables exist in production,
  **empty**: nothing has written to them. The generated migration never
  drops or rewrites a table, so a reviewed script,
  `inst/sql/data/0.16.0_drop_empty_diagnostics_tables.sql`, removes the
  old shape first; it refuses to run if any of the five holds a row.
  Order: run that script, then the generated script
  ([`schema_migration_sql()`](https://immunoplex.github.io/curveRcore/reference/schema_migration_sql.md)),
  which creates the five tables of the 0.10.0 shape; then
  [`schema_drift()`](https://immunoplex.github.io/curveRcore/reference/schema_drift.md)
  should report nothing. The card library tables are untouched.
- **The schema is 0.10.0.** The migration to apply is generated from the
  snapshot, as in 0.15.0. The move of the older schema help notes
  (decision 38 of the pattern worker design note) shifts to 0.17.0.
- Readers of the diagnostics tables (`i-spi-compute`, `curveRpatterns`)
  are not affected until they use them: nothing reads or writes them
  yet. `curveRpatterns` 0.2.0 requires this release.

## curveRcore 0.15.2

- **The structure fingerprint of a generated migration no longer depends
  on the server version.** The precondition of a generated script
  compares the database’s fingerprint with the one the script was made
  for. The fingerprint used the text PostgreSQL writes for check
  expressions and indexes, which differs between server versions (the
  same two check constraints of the production database read differently
  on PostgreSQL 14 and 16), so a script generated from a copy loaded on
  one version would have **refused to run** on a database of another.
  Constraints now enter the fingerprint by name, kind, columns and the
  table and columns they point to; indexes by name, table, uniqueness
  and columns; columns as before (name, type, nullability, default). On
  the production structure the fingerprint is now identical on the
  server (PostgreSQL 14.12) and on its copy loaded into PostgreSQL 16. A
  change inside a check expression no longer changes the fingerprint;
  [`schema_drift()`](https://immunoplex.github.io/curveRcore/reference/schema_drift.md)
  finds it. No change to the schema (0.9.1) or to any model code.
- Found when preparing the first real migration for the production
  database.

## curveRcore 0.15.1

- **Found by running the generator on the production structure (the
  first real-state test of 0.15.0):** four check constraints had the
  right definition under another name. Production calls them
  `calib_draws_param_scope_chk`, `calib_draws_sample_kind_chk`,
  `calib_samples_censor_class_chk` and `calib_samples_censor_type_chk`;
  the 0.15.0 snapshot left them unnamed, so PostgreSQL named them
  `..._check`. The snapshot now names them as production does, so a
  generated script no longer adds a second copy of each. Schema 0.9.1;
  only databases built from the snapshot are affected (production
  already has these names).
- **The generator and the drift test recognise a probable rename.** A
  constraint or index that is missing and one that is extra on the same
  table with the same definition are reported as one object under two
  names (`status = "renamed"` in
  [`schema_drift()`](https://immunoplex.github.io/curveRcore/reference/schema_drift.md))
  and become a REVIEW block with the commented `RENAME` statement,
  instead of an added duplicate and a stray object. A person decides;
  nothing is renamed by the script.
- The first generated script for the production structure: ten tables,
  their constraints and six indexes, and no REVIEW block other than the
  renames above. 98 objects of the database that are not in the snapshot
  were reported and none was dropped.

## curveRcore 0.15.0

- **BREAKING for anything that reads the SQL file: the schema is now a
  tested snapshot in `inst/sql/`, in two files, and `R/calib_schema.sql`
  is gone.** `core_schema.sql` (projects, the raw assay tables, the
  curve registry, the settings functions, the `*_for_fit` views, their
  triggers and sequences) loads first; `calib_schema.sql` (the `calib_*`
  tables) loads second. Both are required. A new database loads them
  with `psql`; the release carries both files and `SHA256SUMS`. The
  snapshot is the single source of the schema: a change is made by
  editing it, testing it and releasing.
  [`calib_schema_version()`](https://immunoplex.github.io/curveRcore/reference/calib_schema_version.md)
  is now `"0.9.0"`.
- **Existing databases reach the snapshot through a generated
  migration.** `schema_migration_sql(con, target_con, file)` compares a
  database with a scratch database loaded from the snapshot (on the same
  server) and writes one script for a person to read and run with
  `psql`. It executes nothing. Everything additive is in the script, in
  one transaction: tables, columns, sequences, defaults, constraints
  (each preceded by a check that the existing rows satisfy it), indexes,
  views, functions and triggers. A type change, a new `NOT NULL`, a
  changed constraint, index or sequence, an identity column added to a
  table that has rows, and a view whose columns changed are commented
  REVIEW blocks. Objects in the database that are not in the snapshot
  are reported and never dropped. Nothing in a script drops an object or
  deletes data. A precondition checks that the database has the
  structure fingerprint the script was made for.
  `inst/scripts/build_scratch_schema.sh` and
  `inst/scripts/generate_migration.sh` wrap the steps.
- **A drift test.** `schema_drift(con, target_con)` reports every
  difference between a database and the snapshot: missing, extra or
  different tables, columns, sequences, constraints, indexes, views,
  functions and triggers. Views are compared on a canonical text,
  because PostgreSQL does not write a view’s text back the same way
  after recreating it. One difference is listed and not counted:
  `curve_lookup_real_project_chk` is `project_id > 0` in the snapshot
  and `project_id >= 16` in production
  ([`schema_allowed_differences()`](https://immunoplex.github.io/curveRcore/reference/schema_allowed_differences.md)).
- **Ten new tables (schema 0.9.0).** Eight store the fit diagnostics and
  pattern results the worker will write: `calib_diag_run`,
  `calib_diag_unit`, `calib_diag_unit_curve`, `calib_diag_pattern`,
  `calib_diag_finding` (results, under one run id per evaluation of an
  experiment) and `calib_diag_rules`, `calib_diag_card`,
  `calib_diag_topic` (the card library, per rule version).
  `schema_migrations` is the ledger: one row per snapshot load or
  applied generated script. `calib_schema_help` holds the notes on
  tables and columns. See `calib_diag_SPEC.md`. The card’s end is stored
  in `card_end`.
- **The data contract is a registry.**
  [`calib_contract()`](https://immunoplex.github.io/curveRcore/reference/calib_contract.md)
  and
  [`calib_contract_tables()`](https://immunoplex.github.io/curveRcore/reference/calib_contract_tables.md)
  describe 15 tables (the weights and point-estimate tables, the ten new
  tables) column by column.
  [`validate_diag_table()`](https://immunoplex.github.io/curveRcore/reference/validate_diag_table.md)
  checks rows before they are written to the diagnostics tables.
  `check_schema(con, uses)` checks a database against what a program
  declares it uses and against the contract; `schema_status(con)`
  reports the recorded version, the ledger and the structure
  fingerprint;
  [`calib_schema_sql()`](https://immunoplex.github.io/curveRcore/reference/calib_schema_sql.md)
  returns the snapshot text.
  [`weights_contract()`](https://immunoplex.github.io/curveRcore/reference/weights_contract.md)
  and
  [`point_estimates_contract()`](https://immunoplex.github.io/curveRcore/reference/point_estimates_contract.md)
  are unchanged.
- **The snapshot was brought up to the live database.**
  `calib_samples.agroup` is `varchar(128)`;
  `calib_samples_pcov_gate_class_chk` and five indexes were missing
  (`idx_calib_samples_patient`, `idx_calib_samples_agroup`,
  `idx_calib_fit_best`, `idx_calib_settings_scope`,
  `ix_calib_standards_cm`); the core file adds six indexes of
  `curve_lookup`, `annotation_level`, `xmap_header` and `xmap_sample`.
- **The migrations of earlier releases moved here from i-spi-compute**
  as an ordinary commit, with no change to history, into
  `inst/sql/history/` (002 to 017 and the legacy keying script), with
  `MANIFEST.csv` recording the SHA-256, size and source commit of each
  file. They are history and templates for data backfills, not a way to
  build a database. `inst/sql/data/` holds reviewed data scripts;
  `calib_settings_seed_new_params.sql` moved there from `R/`.
- **Tests.** The schema tests build scratch databases with `psql` and
  need a PostgreSQL server (`PGHOST`, `PGUSER`; `PSQL` names the
  client); they are skipped without one. CI now runs them against a
  PostgreSQL 16 service container and builds the release assets
  (`inst/scripts/make_release_assets.sh`: the two snapshot files,
  `history.tar.gz` and `SHA256SUMS`, reproducible).
- Retired in the snapshot, not dropped anywhere: the `bayes_*`, `freq_*`
  and `best_*` tables and sequences, `xmap_study_config`,
  `xmap_dilution_analysis`, `antigen_feature_settings` and the other
  unreferenced objects of the production database. Existing databases
  keep them until their owner drops them.

## curveRcore 0.14.2

- **The group noise-factor cap is raised from 4 to 7.** New exported
  constant `POSTERIOR_NOISE_MAX` (7) is the default of `noise_max` in
  [`posterior_fit_prior()`](https://immunoplex.github.io/curveRcore/reference/posterior_fit_prior.md)
  and
  [`posterior_group()`](https://immunoplex.github.io/curveRcore/reference/posterior_group.md);
  the lower bound stays 1. On project 50, 33 of 110 fit groups sat at
  the old cap of 4, i.e. their samples scatter at least 4 times more
  than the standards, so their intervals were too narrow. The
  `noise_factor` column description now states the cap. Why 7: a group
  at the cap is flagged (its samples scatter at least 7 times more than
  the standards), not widened without limit; a flag at 7 is still
  informative and should move more than half of the groups that sat at
  the old cap of 4 off the cap.
- `post_p_below_lloq` is clamped to \[0, 1\] (15 rows on project 50
  exceeded 1 by under 1e-9 from rounding).
- Correction to the 0.14.1 entry: the share of samples above the upper
  asymptote ranged from 0.4% to 38% (not 10% to 38%).
- `POSTERIOR_RULE_VERSION` is now “post-1.3”. Tests: k bound and version
  strings updated; new tests for a group with 6 times the scatter (k
  near 6), a normal group (k near 1) and the clamp.

## curveRcore 0.14.1

- **The fitted prior is bounded.** On real data (project 50, a first run
  of the prior-based estimates) the fit of the prior ran to the
  optimiser’s limit in 72 of 110 fit groups: spread (SD) 20 on the log10
  scale and a location far outside the concentration grid (up to 780
  log10 units from the LLOQ). The samples of such groups cover the whole
  response range, with 0.4% to 38% above the upper asymptote, so the
  data do not support a narrower assumption, and past an SD of about 3
  the prior is flat over the 8 log10 units of the grid in any case.
  [`posterior_fit_prior()`](https://immunoplex.github.io/curveRcore/reference/posterior_fit_prior.md)
  now searches with the spread between `sd_min` (0.1) and `sd_max` (3)
  and the location inside the range of the grid; a fitted SD at 3
  therefore means “the group’s samples do not support a narrower
  assumption”. Intervals under a flat prior were not affected; the
  stamped `prior_location` and `prior_sd` were meaningless.
  `POSTERIOR_RULE_VERSION` is now “post-1.2”. A test covers a group that
  spans the whole range with a third of the samples above the ceiling.

## curveRcore 0.14.0

- **Default prior for groups with no stored record and too few
  samples.** New
  [`posterior_default_prior()`](https://immunoplex.github.io/curveRcore/reference/posterior_default_prior.md)
  (with `POSTERIOR_DEFAULT_OFFSET` = 0.65 and `POSTERIOR_DEFAULT_SD` =
  2.0): a lognormal with location `log10(LLOQ) + log10(dilution) + 0.65`
  and SD 2.0 (log10), plus the fixed 5% point mass at zero.
  [`posterior_group()`](https://immunoplex.github.io/curveRcore/reference/posterior_group.md)
  uses it when no prior is given and the group has fewer than
  `min_samples` (20) usable samples, and stamps
  `prior_source = "default"`. Before, such a group got
  `prior_source = "none"` and no prior-based values;
  `default_prior = FALSE` restores that. A stored prior still wins, and
  a group with enough samples still fits its own prior.
  `POSTERIOR_RULE_VERSION` is now “post-1.1”.
- Evidence (dev/curve_ends_guides/FINDINGS_fallback_prior_2026-12-07.md
  in i-spi-refactor): 1,752 groups from 25 projects had a median
  location 0.8 log10 above the LLOQ but a between-group SD of 1.65; in a
  leave-one-project-out test the best default was wide (SD 1.8 to 2.2)
  and centred 0.6 to 0.7 above the LLOQ, about 0.8 log-likelihood units
  per sample below a group’s own fitted prior; in simulation with the
  true group location from 2 below to 3.5 above the LLOQ, 95% intervals
  covered 97.7%.

## curveRcore 0.13.0

- **Prior-based posterior summaries for test samples** (design:
  dev/curve_ends_guides/PLAN_posterior_implementation_2026-12-07.md in
  i-spi-refactor; guide Section 7). New
  [`posterior_grid()`](https://immunoplex.github.io/curveRcore/reference/posterior_grid.md),
  [`posterior_curve_matrices()`](https://immunoplex.github.io/curveRcore/reference/posterior_curve_matrices.md),
  [`posterior_likelihood()`](https://immunoplex.github.io/curveRcore/reference/posterior_likelihood.md),
  [`posterior_fit_prior()`](https://immunoplex.github.io/curveRcore/reference/posterior_fit_prior.md),
  [`posterior_summarize()`](https://immunoplex.github.io/curveRcore/reference/posterior_summarize.md),
  [`posterior_group()`](https://immunoplex.github.io/curveRcore/reference/posterior_group.md),
  [`posterior_columns()`](https://immunoplex.github.io/curveRcore/reference/posterior_columns.md)
  and `POSTERIOR_RULE_VERSION` (“post-1.0”). The likelihood of each
  sample is evaluated on a concentration grid (a point at exactly zero
  plus a log10 grid), averaged over curve draws, and combined with a
  prior: a point mass at zero (5% by default, fixed) and a lognormal
  fitted to the fit group’s samples (or borrowed from a stored record).
  The prior acts on dilution-corrected concentration.
- A group noise factor k (between 1 and 7 since 0.14.2; 4 before)
  multiplies the sample noise and is estimated with the prior, so
  intervals widen when samples are noisier than the standards
  (simulation: coverage 71-86% without, 96-97% with, at 2-3 times the
  noise).
- Samples whose signal lies above the range of the standards get
  `post_status = "above_standards"` and no prior-based values.
  Quantiles/means that run into the top of the grid are `NA`.
- Schema 0.8.0: twelve nullable columns on `madi_results.calib_samples`
  (`post_*`, `prior_*`, `noise_factor`). The existing interval,
  probability, class and single-number columns are unchanged.

## curveRcore 0.12.1

- **Fix: `low_spike` was rejected by
  [`validate_point_estimates()`](https://immunoplex.github.io/curveRcore/reference/validate_point_estimates.md).**
  The low-end mask (`low_end_handling = "mask"`, 0.12.0) writes
  `exclusion_reason = "low_spike"`, but the allowed values stopped at
  `none`, `masked`, `prozone`, `lod`. Every fit group with a masked
  low-end well therefore failed the check and the worker skipped the
  point estimates of that group’s standards and controls (the estimate
  columns of `calib_standards` and the rows of `calib_controls` stayed
  empty; sample estimates are written by a different step). `low_spike`
  is now allowed, and the contract descriptions of `exclusion_reason`
  list all five values. No change to any fit or estimate. A test covers
  every value the pipeline writes.

## curveRcore 0.12.0

- [`preprocess_standards()`](https://immunoplex.github.io/curveRcore/reference/preprocess_standards.md)
  gains `low_end_handling` (`none` by default, `flag`, `mask`) and
  `low_end_args`. Detection runs on the model-space response (after the
  blank operation, offset and log10), across the plates of the fit
  group, and only when `is_log_response` is TRUE. The result gains
  `low_end` (flagged wells, with `masked` and `guard`) and
  `low_end_assessment` (per curve). Masked wells carry
  `exclusion_reason = "low_spike"`.

## curveRcore 0.11.0

### Low-end (dilute-end) calibrator spike detection

- New
  [`detect_low_end()`](https://immunoplex.github.io/curveRcore/reference/detect_low_end.md),
  [`low_end_mask()`](https://immunoplex.github.io/curveRcore/reference/low_end_mask.md),
  [`apply_low_end()`](https://immunoplex.github.io/curveRcore/reference/apply_low_end.md),
  [`resolve_low_end_handling()`](https://immunoplex.github.io/curveRcore/reference/resolve_low_end_handling.md),
  `LOW_END_HANDLING` (`none`, `flag`, `mask`; default `flag`) and
  `LOW_END_RULE_VERSION`.
- Rule: for the `low_end_levels` (3) most dilute levels, a robust
  two-way (median polish) fit across the plates of one fit group gives
  each well’s deviation; sigma is
  `max(1.4826 * MAD, low_end_min_sd = 0.03 log10)`; a well is flagged
  beyond `low_end_sd` (4) sigmas, spikes and dips (`low_end_sides`), at
  most `low_end_max_per_curve` (2) per curve. Groups with fewer than
  `low_end_min_plates` (6) plates use a within-curve fallback with a
  threshold one SD higher.
- Masking sets `exclusion_reason = "low_spike"` and keeps at least
  `max(min_levels, n_params + 1)` levels on the curve
  (`guard = "min_levels"`).
- Known limit: plate offsets come from the same few levels, so two
  same-direction flags on one plate cancel each other and are not
  detected.
- Origin: GAPS projects 17 and 50 (dev/PLAN_low_end_mask_2026-12-03 in
  i-spi-refactor).

## curveRcore 0.10.0

### Tie rule for model selection (parsimony)

- [`select_best_eligible()`](https://immunoplex.github.io/curveRcore/reference/select_best_eligible.md)
  gains an optional tie rule: `tie_threshold`, `tie_pointwise`,
  `tie_se_mult` (default 2) and `n_params`. An eligible model whose
  ranking score is within `tie_threshold` of the best eligible score, or
  within `tie_se_mult` standard errors of the paired difference (from
  the pointwise contributions, as `loo::loo_compare()` computes it), is
  tied with it; among tied models the one with the fewest parameters is
  chosen, then the better score. The rule only ever moves the choice to
  a simpler model. Without `tie_threshold` (the default) selection is
  unchanged, so curveRfreq’s AIC selection is unaffected.
- Origin: curveRbayes LOO scores of four eligible models within 0.7 elpd
  of each other (far inside their standard errors), where the top model
  flipped between logistic5 and loglogistic5 when the chains were
  perturbed (here by changing the units of the concentration axis),
  moving back-calculated concentrations by up to 0.45 log10 near the
  ends of the curve.
- The result gains `best_by_score` (the top score before the rule),
  `tied_models` and `tie_table` (`model_name`, `score`, `gap`, `se_gap`,
  `n_params`, `tied`); with the rule the criterion label gets
  `+parsimony`.
- New
  [`model_n_params()`](https://immunoplex.github.io/curveRcore/reference/model_n_params.md):
  4 for `logistic4`, `loglogistic4`, `gompertz4`; 5 for `logistic5`,
  `loglogistic5`.

## curveRcore 0.9.0

### Hook (prozone) detection and masking

- New
  [`detect_hook()`](https://immunoplex.github.io/curveRcore/reference/detect_hook.md),
  [`hook_mask()`](https://immunoplex.github.io/curveRcore/reference/hook_mask.md)
  and
  [`apply_hook_mask()`](https://immunoplex.github.io/curveRcore/reference/apply_hook_mask.md):
  the masking rule measured in the upper-asymptote study. Per curve, the
  peak is the level with the highest mean; a more concentrated level
  that falls more than `hook_mask_sd` noise SDs below the peak is a
  hook; every level from the top down through the least concentrated
  affected level is masked (`included = FALSE`,
  `exclusion_reason = "prozone"`).
  - Noise: the group noise model evaluated at the peak (`noise`,
    e.g. estimated from the rows returned by the new
    [`hook_noise_rows()`](https://immunoplex.github.io/curveRcore/reference/hook_noise_rows.md)).
    Without it, the pooled replicate SD over the peak and the levels
    just below it (`replicate_levels`, default 3); this needs replicate
    wells, so with one well per level nothing is detected and callers
    should pass the noise model.
  - Parity: on the 2,912 curves of the upper-asymptote study,
    [`detect_hook()`](https://immunoplex.github.io/curveRcore/reference/detect_hook.md)
    with the study’s noise reproduces its masks on 2,908 at 1 SD and
    2,911 at 2 SD. The differences are curves with missing responses,
    which are now dropped rather than averaged in.
  - Guards: the peak is never masked; at least
    `max(min_levels, n_params + 1)` levels stay (default 6); at least 2
    levels at or below the peak must exist. Optional cap
    `hook_mask_max_levels` (0 = no cap). A curve stopped by the cap or a
    guard is flagged `unresolved`.
  - Manual masks are honoured and never undone, and wells with no finite
    response are not masked by the rule
    (`hook_mask(response_variable =)`).
- New `HOOK_HANDLING` (`"none"`, `"correct"`, `"mask"`),
  [`resolve_hook_handling()`](https://immunoplex.github.io/curveRcore/reference/resolve_hook_handling.md)
  and `HOOK_RULE_VERSION`.
- [`preprocess_standards()`](https://immunoplex.github.io/curveRcore/reference/preprocess_standards.md)
  gains `hook_handling`, `hook_noise`, `hook_mask_sd`,
  `hook_mask_max_levels`, `hook_n_params` and `curve_col`. With
  `hook_handling = NULL` (default) the legacy `apply_prozone` decides
  (TRUE -\> `"correct"`, FALSE -\> `"none"`), so existing calls
  reproduce exactly. `"mask"` masks on the raw response before any other
  step and returns the per-curve summary as `$hook`; `derived_stats`
  gains `hook_handling`, `n_hook_curves`, `n_hook_masked_levels` and
  `n_hook_unresolved`, and `antigen_fit_options` gains `hook_handling`.
- [`new_study_params()`](https://immunoplex.github.io/curveRcore/reference/new_study_params.md)
  gains `hook_handling`, `hook_mask_sd` (default 1) and
  `hook_mask_max_levels` (default 0); `apply_prozone` is kept, set to
  `hook_handling == "correct"`.

## curveRcore 0.8.0

### Additive + proportional response noise model

- New
  [`noise_sd()`](https://immunoplex.github.io/curveRcore/reference/noise_sd.md),
  `NOISE_MODELS`,
  [`check_noise_model()`](https://immunoplex.github.io/curveRcore/reference/check_noise_model.md)
  and
  [`fit_add_prop_noise()`](https://immunoplex.github.io/curveRcore/reference/fit_add_prop_noise.md):
  a noise model shared by both engines. `"constant"` (default; existing
  fits unchanged) or `"add_prop"`, sigma^2 = sigma_add^2 + (cv \* mu)^2
  on the raw response, converted to the log10 scale by the delta method.
  Valid on either response scale; replaces the power-of-mean term
  `exp(log_sigma0 + slope * log|mu|)`, which was undefined on a log10
  response (mu crosses 0 where the response is 1) and was never enabled
  by the worker.
- [`new_study_params()`](https://immunoplex.github.io/curveRcore/reference/new_study_params.md)
  gains `noise_model` (default `"constant"`).
- [`estimate_points_from_stored()`](https://immunoplex.github.io/curveRcore/reference/estimate_points_from_stored.md)
  gains `is_log_response`; reads the frequentist terms `sigma_add`, `cv`
  (per-point response SD) and Bayesian `noise$noise_model = "add_prop"`
  with `sigma_add`, `cv` draws. The `use_hetero` / `log_sigma0` path is
  removed.

### One rule for values \<= 0 and blank subtraction

- New
  [`compute_response_adjustment()`](https://immunoplex.github.io/curveRcore/reference/compute_response_adjustment.md):
  one response adjustment per fit group, computed from the included
  calibrators (standard points), controls and test samples — never the
  blanks. On the log-response path, if every value is \> 0 nothing
  changes; if any is \<= 0, the offset `-min + delta` (default
  `delta = 0.001` response units) is added to every value so each well
  is kept and estimated. Replaces the floors that put standards at 1% of
  the smallest positive response and samples at 1e-6.
- New
  [`transform_sample_response()`](https://immunoplex.github.io/curveRcore/reference/transform_sample_response.md)
  and
  [`untransform_response()`](https://immunoplex.github.io/curveRcore/reference/untransform_response.md):
  the single transform (and inverse) for samples and controls, matching
  what
  [`preprocess_standards()`](https://immunoplex.github.io/curveRcore/reference/preprocess_standards.md)
  does to the standards.
- [`preprocess_standards()`](https://immunoplex.github.io/curveRcore/reference/preprocess_standards.md)
  gains `response_adjustment` (the group-wide adjustment; computed from
  the standards alone when NULL) and `offset_delta`. It returns
  `response_adjustment`, and `derived_stats` now records `blank_centre`,
  `blank_value`, `response_offset`, `offset_delta` and `n_nonpositive`.
  Data whose responses are all \> 0 give identical results.
- Blank subtraction (opt-in only; the default stays `"ignored"`): values
  that become \<= 0 are no longer floored at 1 (log) / 0 (linear); the
  offset handles them. The blank centre is the geometric mean when every
  included blank is \> 0 (unchanged) and the arithmetic mean when any
  blank is \<= 0 (the geometric mean silently dropped those blanks).

## curveRcore 0.7.1

### Data contract: options and diagnostics of the weights fit

- `calib_weights_fit` gains a nullable `fit_options` column (text
  holding a JSON object): the options the additive precision-weights fit
  actually used (`use_censoring`, `patient_col`, `plate_col`,
  `fix_beta1`, `fix_kappa`), so a stored weight set says how it was
  made. `NULL` for multiplicative rows and for rows written before
  0.7.1. Added to
  [`weights_contract()`](https://immunoplex.github.io/curveRcore/reference/weights_contract.md)
  and `R/calib_schema.sql`.
- `calib_weights_fit` gains six nullable diagnostic columns, filled for
  both weights models so they are judged on the same footing:
  `rhat_max`, `n_divergent` and `ess_min` (did the sampler converge),
  `ident_sd_ratio` (did the data rather than the prior set the key scale
  parameter: log kappa for the additive model, beta1 for the
  multiplicative one) and `resid_sd`, `resid_sd_ratio` (does the
  variance model describe the scaled residuals across the range of se).
  `NULL` for rows written before 0.7.1.
- [`calib_schema_version()`](https://immunoplex.github.io/curveRcore/reference/calib_schema_version.md)
  is now `"0.7.1"`; applying `calib_schema.sql` records it in
  `madi_results.schema_version`. In i-spi-compute this is migration 012.

## curveRcore 0.7.0

### Data contract: estimates and expected values for controls and calibrators

- New table `calib_controls` in `R/calib_schema.sql`: one row per
  control well, curve and method, with the same modelled estimates
  `calib_samples` holds for test samples (back-calculated concentration,
  pcov, precision gate, censoring, draw quantiles and probabilities),
  plus the control’s `source` (its name, e.g. `QC1 (Low)`), `included` /
  `exclusion_reason` / `mask_reason` (masked controls are estimated too)
  and the response columns.
- `calib_standards` gains the same estimate columns, plus `recovery_pct`
  (estimated / nominal, %), as nullable `ADD COLUMN IF NOT EXISTS`
  additions. For standards `pcov_rmse` includes the bias against the
  nominal value. The key and the existing columns are unchanged.
- New table `control_reference` (expected values of controls, with
  acceptance limits, SD, lot, basis and validity period; owned by I-SPI)
  and view `calib_controls_qc` (each control estimate with the value in
  force on its run date: recovery, z-score, within limits).
- New
  [`point_estimates_contract()`](https://immunoplex.github.io/curveRcore/reference/point_estimates_contract.md)
  and
  [`validate_point_estimates()`](https://immunoplex.github.io/curveRcore/reference/validate_point_estimates.md)
  for the three tables; a test keeps the DDL and the contract in sync.
- New
  [`standard_recovery()`](https://immunoplex.github.io/curveRcore/reference/standard_recovery.md)
  and
  [`add_standard_recovery_multiplate()`](https://immunoplex.github.io/curveRcore/reference/add_standard_recovery_multiplate.md).
- New
  [`estimate_points_from_stored()`](https://immunoplex.github.io/curveRcore/reference/estimate_points_from_stored.md):
  back-calculates controls or standards from a stored fit (parameters,
  precision profile, limits, draws) without refitting. Used once to fill
  the new columns for curves fitted before 0.7.0. Checked against
  curveRfreq and curveRbayes (see `calib_points_SPEC.md`).
- [`classify_pcov_gates_multiplate()`](https://immunoplex.github.io/curveRcore/reference/classify_pcov_gates_multiplate.md)
  and
  [`classify_censoring_multiplate()`](https://immunoplex.github.io/curveRcore/reference/classify_censoring_multiplate.md)
  now also process `$controls` and `$standard_estimates` on each curve’s
  result when present. Results without them are handled exactly as
  before.

### Release manifest

- New table `schema_version`; applying `calib_schema.sql` records
  `calib_schema` 0.7.0. New
  [`calib_schema_version()`](https://immunoplex.github.io/curveRcore/reference/calib_schema_version.md).
- `calib_run` gains `manifest` (jsonb): the composite release manifest a
  job ran under. New
  [`release_manifest()`](https://immunoplex.github.io/curveRcore/reference/release_manifest.md)
  (R, curveR packages, CmdStan, calib schema, renv lock hash, plus the
  caller’s component, version and commit) and
  [`manifest_json()`](https://immunoplex.github.io/curveRcore/reference/manifest_json.md).

### Other

- `calib_schema.sql` no longer names a personal database role in its
  comments.
- Design: `calib_points_SPEC.md`.

## curveRcore 0.6.0

### Data contract: precision-weight tables

- `R/calib_schema.sql` now defines `calib_weights` (per sample) and
  `calib_weights_fit` (per multiplate group), transcribed verbatim from
  the live DB. They were created by i-spi-compute migration 004 and were
  missing from the contract.
- Both tables are extended so one table holds the weights from either
  model, with keys unchanged (same sample hierarchy as `calib_samples`):
  a `model` column (default `multiplicative`, the model of every earlier
  row), `weights_pkg_version`, and the fields of the additive
  measurement-error model (per sample: `v_meas`, `tau2`, `reliability`
  with interval, `censor_type`, `bound`; per fit: `tau`, `kappa`,
  `reliability`, `fix_beta1`, `n_censored`, `identifiability`, with
  intervals). All new columns are nullable, so existing rows stay valid.
  The additions are idempotent `ADD COLUMN IF NOT EXISTS` statements.
  Design: `calib_weights_SPEC.md`.
- New
  [`weights_contract()`](https://immunoplex.github.io/curveRcore/reference/weights_contract.md)
  returns the column-level definition (type, key, which model a column
  applies to, description); new
  [`validate_weights_table()`](https://immunoplex.github.io/curveRcore/reference/validate_weights_table.md)
  checks rows against it before they are written. A test keeps the DDL
  and the contract in sync.

## curveRcore 0.5.2

### Documentation

- [`vignette("getting-started")`](https://immunoplex.github.io/curveRcore/articles/getting-started.md)
  gains a **Censoring** section (classes, bounds,
  [`classify_censoring()`](https://immunoplex.github.io/curveRcore/reference/classify_censoring.md),
  [`summarize_conc_draws()`](https://immunoplex.github.io/curveRcore/reference/summarize_conc_draws.md),
  and why censored samples should not be dropped or substituted) and a
  **Precision weights with curveRweights** section (the weight model,
  the workflow, and why weights and censoring are separate tools). The
  ecosystem overview now includes curveRweights.

## curveRcore 0.5.1

### Fixed analytic inverse-curve gradients (delta-method SEs)

- [`grad_logistic5()`](https://immunoplex.github.io/curveRcore/reference/grad_logistic5.md)
  and
  [`grad_gompertz4()`](https://immunoplex.github.io/curveRcore/reference/grad_gompertz4.md):
  dx/da was set equal to (minus) dx/dy, missing the (d - a) dependence
  of the inverse;
  [`grad_logistic5()`](https://immunoplex.github.io/curveRcore/reference/grad_logistic5.md)
  also returned dx/dy with the wrong sign.
- [`grad_loglogistic5()`](https://immunoplex.github.io/curveRcore/reference/grad_loglogistic5.md):
  dx/da, dx/dd and dx/dg corrected;
  [`grad_loglogistic4()`](https://immunoplex.github.io/curveRcore/reference/grad_loglogistic4.md)
  and `grad_inv_loglogistic4_fixed()`: dx/dd sign corrected;
  `grad_inv_loglogistic5_fixed()`: sign of the 1/g term of dx/dg
  corrected.
- These feed the delta-method sample SEs in curveRfreq; NLS 5PL,
  Gompertz and log-logistic SEs (and CV-based reportability, coverage
  and any precision-profile gate) computed with earlier versions are
  affected. 4PL is unaffected.
- New tests check every analytic gradient, including `grad_y_*_fixed()`,
  against finite differences of the inverse functions at several
  parameter sets (including g \> 1). \# curveRcore 0.5.0

### Out-of-range test samples: censoring, asymmetric intervals, threshold probabilities

- New
  [`classify_censoring()`](https://immunoplex.github.io/curveRcore/reference/classify_censoring.md)
  /
  [`classify_censoring_multiplate()`](https://immunoplex.github.io/curveRcore/reference/classify_censoring_multiplate.md):
  give every back-calculated sample a `censor_class` (`quantified`,
  `lod_to_lloq`, `below_lod`, `below_lloq`, `above_uloq`, `saturated`,
  `no_response`), a `censor_type` (`none`/`left`/`interval`/`right`) and
  natural-scale, dilution-corrected `censor_lower`/`censor_upper`
  bounds. Run after
  [`classify_pcov_gates_multiplate()`](https://immunoplex.github.io/curveRcore/reference/classify_pcov_gates_multiplate.md).
  Classification uses the response scale first, so samples whose point
  estimate could not be inverted (response beyond an asymptote) are now
  placed on the correct side instead of `NA`.
- New
  [`summarize_conc_draws()`](https://immunoplex.github.io/curveRcore/reference/summarize_conc_draws.md):
  the shared per-sample summary both engines use for
  `conc_q_lo`/`conc_q_med`/`conc_q_hi` (2.5/50/97.5% predictive
  quantiles, natural scale, dilution-corrected), `p_below_lloq`,
  `p_above_uloq`, `p_below_cutoff` and `frac_draws_below_a`/`_above_d`.
- New
  [`invert_with_bounds()`](https://immunoplex.github.io/curveRcore/reference/invert_with_bounds.md)
  (internal-use export): keeps draws beyond an asymptote as
  `-Inf`/`+Inf` (censored) instead of dropping them.
- `se_concentration` and `pcov` are unchanged (frozen, §3.3). The new
  `frac_draws_*` columns report how many draws the legacy summaries
  drop.
- `test-pcov_gates.R` is now a real testthat suite (it previously ran as
  an empty test).

## curveRcore 0.4.4

### Documented the study-design-column passthrough contract on `tidy_samples()`

- Any column present on the `samples` frame handed to
  `fit_calibration_freq()`/ `_multiplate()` or `fit_calibration_bayes()`
  survives verbatim into `$samples` – neither
  [`new_calibration_result()`](https://immunoplex.github.io/curveRcore/reference/new_calibration_result.md)/`_multiplate()`
  nor the fitters’ sample-prediction step ever filter columns, they only
  add to the frame they were given. This is now an explicit, documented
  contract (a new `@section` on
  [`tidy_samples()`](https://immunoplex.github.io/curveRcore/reference/tidy_samples.md))
  rather than an implicit side effect, since it is the supported
  mechanism for threading study-design metadata (e.g. `timeperiod`,
  `agroup`) through to `curveRweights::as_weight_data(design = ...)`. No
  code change – documentation only.

## curveRcore 0.4.3

### Bug fix: multiplate tidy accessors mis-used `do.call()` for row-binding

- [`tidy_samples()`](https://immunoplex.github.io/curveRcore/reference/tidy_samples.md),
  [`tidy_grid()`](https://immunoplex.github.io/curveRcore/reference/tidy_grid.md),
  [`tidy_hyperparam()`](https://immunoplex.github.io/curveRcore/reference/tidy_hyperparam.md),
  and
  [`tidy_fit_diag()`](https://immunoplex.github.io/curveRcore/reference/tidy_fit_diag.md)
  on a `calibration_result_multiplate` all row-bound plates with
  `do.call(.cr_rbind_fill, parts)`. `.cr_rbind_fill()` takes a single
  `dfs` (list of data frames) argument, so
  [`do.call()`](https://rdrr.io/r/base/do.call.html) — which spreads
  `parts` as *separate* positional arguments — raised
  `"unused arguments"` for any multiplate result with 2+ non-NULL
  plates, and silently misbehaved (the lone data frame’s *columns* were
  iterated instead of a one-element list) for exactly one plate.
- Fixed all five call sites to call `.cr_rbind_fill(parts)` directly.
  Added `tests/testthat/test-tidy_extractors.R`, covering both the
  1-plate and 2+-plate cases for every affected accessor.
- No other curveRcore function routes through `.cr_rbind_fill()` or
  these accessors
  ([`compute_detection_limits_multiplate()`](https://immunoplex.github.io/curveRcore/reference/compute_detection_limits_multiplate.md)
  and
  [`classify_pcov_gates_multiplate()`](https://immunoplex.github.io/curveRcore/reference/classify_pcov_gates_multiplate.md)
  loop over `$plates` directly), so this only affects callers of
  [`tidy_samples()`](https://immunoplex.github.io/curveRcore/reference/tidy_samples.md)/[`tidy_grid()`](https://immunoplex.github.io/curveRcore/reference/tidy_grid.md)/[`tidy_hyperparam()`](https://immunoplex.github.io/curveRcore/reference/tidy_hyperparam.md)/
  [`tidy_fit_diag()`](https://immunoplex.github.io/curveRcore/reference/tidy_fit_diag.md)
  themselves — notably curveRweights’ `as_weight_data()`.

## curveRcore 0.4.2

- Created a new pcov_gate_class and changed the basis for pcov_pass
  classifcations.

## curveRcore 0.4.1

- new_antigen_constraints() default pcov_threshold is now 20 (was 15),
  matching the fitting-engine default and removing the mismatch that let
  sample-level pcov_pass diverge from the grid/LOQ threshold.

## curveRcore 0.4.0 (2026-07-29)

- **Fixed the inflection-point calculation.** `inflect_x` no longer
  snaps to the flat lower asymptote (~log10(grid_min_conc) = -4). Added
  [`compute_inflection()`](https://immunoplex.github.io/curveRcore/reference/compute_inflection.md),
  which returns the exact closed-form inflection from the fitted
  parameters (x = c for logistic4/gompertz4/loglogistic5; x = c +
  b\*ln(g) for logistic5), with y evaluated through the model’s own
  forward function.
- Hardened the grid-based inflection fallback to locate the steepest
  point (argmax \|dy/dx\|) instead of min \|d2y/dx2\|, making it immune
  to flat grid tails.

## curveRcore 0.3.0

### Mask-aware preprocessing

- [`preprocess_standards()`](https://immunoplex.github.io/curveRcore/reference/preprocess_standards.md)
  and its helpers
  ([`correct_prozone()`](https://immunoplex.github.io/curveRcore/reference/correct_prozone.md),
  [`perform_blank_operation()`](https://immunoplex.github.io/curveRcore/reference/perform_blank_operation.md),
  [`include_blanks_conc()`](https://immunoplex.github.io/curveRcore/reference/include_blanks_conc.md),
  [`compute_log_response()`](https://immunoplex.github.io/curveRcore/reference/compute_log_response.md))
  are now **mask-aware**. A new `include_col` argument (default
  `"included"`, a logical column; `TRUE` = used in the fit, `FALSE` =
  masked) threads through the pipeline. Every set-level statistic —
  prozone peak, blank geometric mean, adaptive log floor, and
  minimum-concentration anchor — is computed from the **included** rows
  only, while the resulting transforms are applied to **all** rows.
  Masked points therefore land on the same axes as the fitted points
  without ever influencing them.
- **Backward compatible.** When `include_col` is absent from a frame,
  every row is treated as included and the numeric output is identical
  to 0.2.0. This is covered by a regression guard in
  `tests/testthat/test-preprocess-mask.R`.
- [`correct_prozone()`](https://immunoplex.github.io/curveRcore/reference/correct_prozone.md)
  no longer drops rows with missing response/concentration; grain is
  preserved so masked/blank rows survive the pipeline. The peak
  reference is exposed via `attr(., "prozone_peak_response")` /
  `"prozone_logc_at_peak"`.
- [`compute_log_response()`](https://immunoplex.github.io/curveRcore/reference/compute_log_response.md)
  gains a `floor_value` argument so a single adaptive floor (derived
  from included standards) can be shared across the standards and blanks
  frames, keeping both on the same response axis.
- **Blanks are never subtracted automatically.** Documented explicitly:
  with the default `blank_option = "ignored"` the returned `blanks` are
  transformed for display/persistence only and the standards are
  untouched. Subtraction of the included-blank geometric mean occurs
  solely under the explicit `"subtracted"`, `"subtracted_3x"`,
  `"subtracted_10x"` options (and `"included"` adds it as an extra fit
  point). All blank statistics use the *included* blanks only.

### New `preprocess_standards()` return shape

- The return is now a list of `data`, **`blanks`** (all blank rows,
  transformed onto the standards’ floor, with `included` and a pristine
  `assay_response_raw` column), `antigen_fit_options`, and
  **`derived_stats`** (`blank_geomean`, `prozone_peak_response`,
  `prozone_logc_at_peak`, `response_floor`,
  `min_included_concentration`). `$data` is unchanged for existing
  callers and additionally carries the `included` and
  `assay_response_raw` columns. This is the material the batch worker
  persists to `madi_results.calib_standards` / `calib_blanks`.

### Downstream engines unaffected

- curveRfreq, curveRbayes, and curveRweights require **no change**: the
  worker filters to the included subset (`pp$data[pp$data$included, ]`)
  before fitting, so the fitters never see a masked row and the fit is
  byte-identical to before.

## curveRcore 0.2.0

- Initial release.
- Five canonical forward models: `logistic4`, `logistic5`,
  `loglogistic4`, `loglogistic5`, `gompertz4`.
- Shared `calibration_result` S3 class.
- Eligibility gating via
  [`assess_model_eligibility()`](https://immunoplex.github.io/curveRcore/reference/assess_model_eligibility.md)
  and
  [`select_best_eligible()`](https://immunoplex.github.io/curveRcore/reference/select_best_eligible.md).
- Full detection/quantification limit suite (LOD, LLOQ, ULOQ).
