# Detect (and Optionally Mask) Low-End Wells in One Step

Detect (and Optionally Mask) Low-End Wells in One Step

## Usage

``` r
apply_low_end(
  data,
  response_variable,
  is_log_response = TRUE,
  low_end_handling = "flag",
  offset = 0,
  n_params = 5L,
  min_levels = 5L,
  ...,
  curve_col = "curve_id",
  dilution_col = "dilution",
  include_col = "included",
  reason_col = "exclusion_reason"
)
```

## Arguments

- data:

  Data frame of the standards of ONE fit group (all plates that share a
  dilution series; raw response).

- response_variable:

  Character. Response column.

- is_log_response:

  Logical. Detect on the log10 scale?

- low_end_handling:

  One of
  [LOW_END_HANDLING](https://immunoplex.github.io/curveRcore/reference/LOW_END_HANDLING.md).
  `"none"` returns `data` untouched with empty attributes; `"flag"`
  records flags only; `"mask"` also masks them.

- offset:

  Numeric. Response offset added before log10.

- n_params, min_levels:

  Guard, as in
  [`hook_mask()`](https://immunoplex.github.io/curveRcore/reference/hook_mask.md).

- ...:

  Passed on to
  [`detect_low_end()`](https://immunoplex.github.io/curveRcore/reference/detect_low_end.md).

- curve_col, dilution_col, include_col:

  Column names. Larger dilution = more dilute.

- reason_col:

  Name of the column that records why a well is excluded (default
  `"exclusion_reason"`).

## Value

`data` with `attr(., "low_end_summary")` and
`attr(., "low_end_assessment")`.
