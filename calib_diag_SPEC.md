# Stored fit diagnostics and pattern results (schema 0.9.0; reshaped in 0.10.0; group table in 0.11.0)

> **The basis rule.** `curve_id` of `curve_lookup` is the basis of every
> per-fit result. A table that holds a result about a fit is keyed by
> `curve_id` (and by `method` where a curve has more than one fit).
> Nothing is stored at a broader grain, with ONE reviewed exception
> (0.11.0): `calib_diag_group` holds the part shared by the curves
> fitted together once per run, `multiplate_group_id` and `method`,
> instead of copying it onto every member curve. Nothing recreates
> `curve_lookup` or copies its columns.
> [`calib_grain()`](https://immunoplex.github.io/curveRcore/reference/calib_grain.md)
> declares the grain of every table; a test fails when the declaration
> and the schema disagree. Moving away from `curve_id` as the basis is a
> major act: it needs a reviewed edit of the declaration, a “Contract
> change” section in `NEWS.md` and a version number that marks it.

**0.10.0 (curveRcore 0.16.0, a contract change).** Every diagnostic is
per curve and method; the tables keyed by fit unit (`calib_diag_unit`,
`calib_diag_unit_curve`) were removed. The table list and decisions 1
and 6 below describe the 0.10.0 shape; the unit-keyed text of the 0.9.0
design is superseded.

**Goal.** Store, once per evaluation of an experiment, the fit
diagnostic findings and the pattern results that the fit diagnostics
report shows, together with the card text that matches the rules that
produced them. The app then shows what was stored and runs no evaluation
of its own.

**Ownership.** The schema is defined here (`inst/sql/calib_schema.sql`,
described by
[`calib_contract()`](https://immunoplex.github.io/curveRcore/reference/calib_contract.md)
and checked by
[`validate_diag_table()`](https://immunoplex.github.io/curveRcore/reference/validate_diag_table.md)).
The pattern package (`curveRpatterns`) produces the values; the
i-spi-compute worker writes them; I-SPI reads them like any other
`calib_*` table. Nothing else is needed to read a stored result.

## The tables

Result tables, written for each evaluation:

| Table | One row per | Key |
|----|----|----|
| `calib_diag_run` | evaluation of an experiment (metadata only: hash, versions, status, the four stamps) | `run_id` (given by the database) |
| `calib_diag_curve` | curve and method of an evaluation, with the curve’s detail | (`run_id`, `curve_id`, `method`) |
| `calib_diag_group` | run, multiplate group, method and fit job (the fit unit): the detail shared by the curves fitted together, stored once (0.11.0; **the one table not keyed by `curve_id`**) | (`run_id`, `multiplate_group_id`, `method`, `fit_job_id`); a curve finds it through `curve_lookup.multiplate_group_id`, its `method` and its own `fit_job_id`; no foreign key to `curve_lookup` |
| `calib_diag_pattern` | curve, method and pattern | (`run_id`, `curve_id`, `method`, `pattern`); `basis` is `curve` or `fit group` |
| `calib_diag_finding` | curve, method and finding | (`run_id`, `curve_id`, `method`, `finding`); `basis` is `curve`, `fit group` or `experiment` |
| `calib_diag_action` | curve, method and strategy action | (`run_id`, `curve_id`, `method`, `priority`, `action`) |

The pattern, finding and action rows refer to `calib_diag_curve` with
(`run_id`, `curve_id`, `method`) and to `curve_lookup` with `curve_id`.
No column of `curve_lookup` is copied: readers join on `curve_id`. A
fact that belongs to a whole fit group (the curves fitted together: same
method, multiplate group and fit job) or to the experiment is copied
onto each member curve, and `basis` says so.

Reference tables, the card library, written once per published rule
version:

| Table | One row per | Key |
|----|----|----|
| `calib_diag_rules` | rule version | `rule_version` |
| `calib_diag_card` | rule version and card | (`rule_version`, `card_id`) |
| `calib_diag_topic` | rule version and help topic | (`rule_version`, `topic_id`) |

Two further tables belong to the schema itself: `schema_migrations` (the
ledger of snapshot loads and applied generated scripts) and
`calib_schema_help` (notes on the tables and columns). Column by column,
see
[`calib_contract()`](https://immunoplex.github.io/curveRcore/reference/calib_contract.md).

## Decisions

1.  **Findings and patterns are separate tables.** A pattern row is a
    curve by method by pattern with JSON evidence; a finding row is a
    curve by method by finding with text. One shared `run_id` keeps the
    two consistent.
2.  **One run id per evaluation.** The worker writes a new run and all
    its rows in one transaction, sets `is_current` on it and clears it
    on the earlier run of that experiment. A partial unique index allows
    at most one current run per experiment. A failed evaluation leaves
    the earlier current run in place and records its message in `error`.
3.  **Retention.** The latest two runs keep their detail rows; the
    detail rows of older runs are deleted in the same transaction and
    the run row stays with `details_pruned = true`. Deleting a run
    removes everything beneath it.
4.  **Out of date.** A stored result is out of date when its
    `input_hash` no longer matches what the evaluation would use now
    (the fits, the settings, the rule version, the report version, the
    package version, the thresholds). The app shows a warning and the
    queue status, and does not recompute.
5.  **The card library is data.** The app picks the card rows with the
    run’s `rule_version`, so the text always matches the run. A rule
    version stays as long as a retained run uses it. Revising a card is
    a new rule version, not a schema change.
6.  **Curve links.** `curve_id` is a foreign key to `curve_lookup`, with
    the same cascade as the other `calib_*` tables: deleting a curve
    removes the rows that refer to it.
7.  **Names.** The curve end of a card is stored in `card_end` (`upper`
    or `lower`); `end` is a reserved word in SQL.

## Reading and writing

- Writers use
  [`validate_diag_table()`](https://immunoplex.github.io/curveRcore/reference/validate_diag_table.md)
  before inserting, so a bad batch is stopped before it reaches the
  database. The database fills in `run_id` of a new run,
  `pattern_row_id`, `created_at`, `is_current` and `details_pruned`.
- A reader declares the tables and columns it uses and checks them with
  [`check_schema()`](https://immunoplex.github.io/curveRcore/reference/check_schema.md).
- A new installation loads the snapshot (`core_schema.sql`, then
  `calib_schema.sql`); an existing database reaches it through a script
  written by
  [`schema_migration_sql()`](https://immunoplex.github.io/curveRcore/reference/schema_migration_sql.md).
