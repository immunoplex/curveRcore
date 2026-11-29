# Detect and Mask the Hook in One Step

Convenience wrapper:
[`detect_hook()`](https://immunoplex.github.io/curveRcore/reference/detect_hook.md)
followed by
[`hook_mask()`](https://immunoplex.github.io/curveRcore/reference/hook_mask.md).
This is what
[`preprocess_standards()`](https://immunoplex.github.io/curveRcore/reference/preprocess_standards.md)
calls when `hook_handling = "mask"`.

## Usage

``` r
apply_hook_mask(
  data,
  response_variable,
  is_log_response = TRUE,
  noise = NULL,
  hook_mask_sd = 1,
  hook_mask_max_levels = 0L,
  n_params = 5L,
  min_levels = 5L,
  curve_col = "curve_id",
  dilution_col = "dilution",
  include_col = "included",
  reason_col = "exclusion_reason",
  offset = 0,
  replicate_levels = 3L
)
```

## Arguments

- data:

  Data frame of standards (raw response; one fit group).

- response_variable:

  Character. Response column.

- is_log_response:

  Logical. Detect on the log10 scale?

- noise:

  NULL, or a list with `noise_model` (`"constant"` or `"add_prop"`) and
  its parameters (`sigma`, or `sigma_add` and `cv`) on the fitting
  scale, as taken by
  [`noise_sd()`](https://immunoplex.github.io/curveRcore/reference/noise_sd.md).

- hook_mask_sd:

  Numeric. Detection threshold in noise SDs (default 1).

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

- offset:

  Numeric. Response offset added before log10 (the group's
  `response_adjustment$offset`; 0 when every response is positive).

- replicate_levels:

  Integer. Levels pooled per curve for the replicate-SD fallback,
  counted from the peak downward (default 3; `Inf` = all levels at or
  below the peak).

## Value

`data` with masks applied and `attr(., "hook_summary")`.
