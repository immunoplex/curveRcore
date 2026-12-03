# Mask the Flagged Low-End Wells

Sets `included = FALSE` and `exclusion_reason = "low_spike"` for the
flagged wells, unless that would leave fewer than
`max(min_levels, n_params + 1)` included levels on the curve (then that
curve's flags are left unmasked and recorded with
`guard = "min_levels"`).

## Usage

``` r
low_end_mask(
  data,
  flags,
  n_params = 5L,
  min_levels = 5L,
  curve_col = "curve_id",
  dilution_col = "dilution",
  include_col = "included",
  reason_col = "exclusion_reason"
)
```

## Arguments

- data:

  The frame passed to
  [`detect_low_end()`](https://immunoplex.github.io/curveRcore/reference/detect_low_end.md).

- flags:

  Output of
  [`detect_low_end()`](https://immunoplex.github.io/curveRcore/reference/detect_low_end.md).

- n_params, min_levels:

  Guard, as in
  [`hook_mask()`](https://immunoplex.github.io/curveRcore/reference/hook_mask.md).

- reason_col, include_col, dilution_col, curve_col:

  Column names.

## Value

`data` with masks applied and `attr(., "low_end_summary")`: the flags
plus `masked` (logical) and `guard`; `attr(., "low_end_assessment")`.
