# Check rows of a diagnostics table before writing them

Verifies that a data frame destined for one of the stored diagnostics
tables (`calib_diag_run`, `calib_diag_curve`, `calib_diag_group`,
`calib_diag_pattern`, `calib_diag_finding`, `calib_diag_action`, or the
card library tables `calib_diag_rules`, `calib_diag_card`,
`calib_diag_topic`) contains no column the contract does not know, has
every key and non-nullable column filled, holds only allowed values
where a column has a fixed vocabulary, and has no duplicate keys.
Columns the database fills in (`run_id` of a new run, `pattern_row_id`,
`created_at`, `is_current`, `details_pruned`, `published_at`) may be
absent. Every result table is keyed by `curve_id` and `method` (the
basis rule, see
[`calib_grain()`](https://immunoplex.github.io/curveRcore/reference/calib_grain.md)),
except `calib_diag_group` (keyed by `multiplate_group_id` and `method`).
Stops with a message listing the problems, so a bad batch is caught
before it reaches the database.

## Usage

``` r
validate_diag_table(
  x,
  table = c("run", "curve", "group", "pattern", "finding", "action", "rules", "card",
    "topic")
)
```

## Arguments

- x:

  Data frame of rows to be written.

- table:

  One of `"run"`, `"curve"`, `"group"`, `"pattern"`, `"finding"`,
  `"action"`, `"rules"`, `"card"`, `"topic"`.

## Value

`x`, invisibly, if it conforms.

## See also

[`calib_contract()`](https://immunoplex.github.io/curveRcore/reference/calib_contract.md)
