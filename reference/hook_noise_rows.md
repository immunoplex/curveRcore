# Rows at or Below Each Curve's Peak

Returns the included rows of each curve whose level is at or below the
curve's peak (the peak level and every less concentrated level). The
hook-free part of the curve is what the group noise for
[`detect_hook()`](https://immunoplex.github.io/curveRcore/reference/detect_hook.md)
should be estimated from, so a hook cannot inflate the noise that is
used to detect it.

## Usage

``` r
hook_noise_rows(
  data,
  response_variable,
  is_log_response = TRUE,
  curve_col = "curve_id",
  dilution_col = "dilution",
  include_col = "included",
  offset = 0
)
```

## Arguments

- data:

  Data frame of standards (raw response; one fit group).

- response_variable:

  Character. Response column.

- is_log_response:

  Logical. Detect on the log10 scale?

- curve_col:

  Character. Curve identifier column (absent = one curve).

- dilution_col:

  Character. Dilution factor column; smaller = more concentrated.

- include_col:

  Character. Logical include column (absent = all rows).

- offset:

  Numeric. Response offset added before log10 (the group's
  `response_adjustment$offset`; 0 when every response is positive).

## Value

`data` restricted to those rows.
