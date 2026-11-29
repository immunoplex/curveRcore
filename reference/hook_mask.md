# Mask the Hook Levels Found by detect_hook()

Step 4 of the hook rule plus its guards. For each curve with a detected
hook, the `n_affected` most concentrated levels are masked
(`include_col = FALSE`, `reason_col = "prozone"`), unless a cap or a
guard stops it:

## Usage

``` r
hook_mask(
  data,
  hooks,
  hook_mask_max_levels = 0L,
  n_params = 5L,
  min_levels = 5L,
  curve_col = "curve_id",
  dilution_col = "dilution",
  include_col = "included",
  reason_col = "exclusion_reason",
  response_variable = NULL
)
```

## Arguments

- data:

  Data frame of standards (the same frame passed to
  [`detect_hook()`](https://immunoplex.github.io/curveRcore/reference/detect_hook.md)).

- hooks:

  Output of
  [`detect_hook()`](https://immunoplex.github.io/curveRcore/reference/detect_hook.md).

- hook_mask_max_levels:

  Integer. Most levels masked per curve; 0 = no cap.

- n_params:

  Integer. Parameters of the largest model to be fitted (default 5).

- min_levels:

  Integer. Minimum included levels kept (default 5).

- curve_col:

  Character. Curve identifier column (absent = one curve).

- dilution_col:

  Character. Dilution factor column; smaller = more concentrated.

- include_col:

  Character. Logical include column (absent = all rows).

- reason_col:

  Character. Exclusion-reason column; created when absent (`"none"` for
  included rows, `"masked"` for excluded ones).

- response_variable:

  Character or NULL. Response column; when given, only wells with a
  finite response are masked.

## Value

`data` with masks applied. The per-curve summary is attached as
`attr(., "hook_summary")`: the columns of `hooks` plus `n_masked`,
`guard` (`"none"`, `"cap"`, `"min_levels"`, `"min_below_peak"`),
`unresolved`, and the list column `masked_dilutions`.

## Details

- **cap**: `hook_mask_max_levels > 0` limits the levels masked per curve
  (0 = no cap, the measured amount).

- **min_levels**: at least `max(min_levels, n_params + 1)` included
  levels stay on the curve.

- **min_below_peak**: at least 2 levels at or below the peak must exist;
  otherwise nothing is masked.

The peak level is never masked (only levels more concentrated than it
can be affected). Rows already excluded (manual masks) keep their status
and reason, and, when `response_variable` is given, wells with no finite
response are left alone (they carry none of the curve's data). When a
cap or guard stops the rule, the most concentrated levels allowed are
masked and the curve is flagged `unresolved` (hook left partly in the
fit).
