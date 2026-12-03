# Detect Low-End Spikes and Dips in One Fit Group

Detect Low-End Spikes and Dips in One Fit Group

## Usage

``` r
detect_low_end(
  data,
  response_variable,
  is_log_response = TRUE,
  offset = 0,
  low_end_sd = 4,
  low_end_min_sd = 0.03,
  low_end_levels = 3L,
  low_end_sides = "both",
  low_end_max_per_curve = 2L,
  low_end_min_plates = 6L,
  min_plates_per_level = 5L,
  fallback_ranks = 5L,
  fallback_extra_sd = 1,
  curve_col = "curve_id",
  dilution_col = "dilution",
  include_col = "included"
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

- offset:

  Numeric. Response offset added before log10.

- low_end_sd:

  Numeric. Threshold in robust SDs (default 4).

- low_end_min_sd:

  Numeric. Floor of the SD on the detection scale (default 0.03 log10).

- low_end_levels:

  Integer. Most dilute levels examined (default 3).

- low_end_sides:

  `"both"` (default), `"high"` or `"low"`.

- low_end_max_per_curve:

  Integer. Most wells flagged per curve, largest \|z\| first; 0 = no cap
  (default 2).

- low_end_min_plates:

  Integer. Plates needed for the cross-plate rule (default 6); smaller
  groups use the within-curve fallback.

- min_plates_per_level:

  Integer. Plates a level needs to be examined by the cross-plate rule
  (default 5).

- fallback_ranks:

  Integer. Most dilute levels the fallback compares against (default 5).

- fallback_extra_sd:

  Numeric. Added to `low_end_sd` for the fallback (default 1).

- curve_col, dilution_col, include_col:

  Column names. Larger dilution = more dilute.

## Value

A data frame of flagged wells (zero rows when none): `row` (index into
`data`), `curve_id`, `dilution`, `rank_dilute`, `side`, `z`, `deviation`
(detection scale) and `method` (`"cross_plate"` or `"within_curve"`).
Attribute `assessment` has one row per curve: `curve_id`, `assessed`,
`method`, `reason`, `n_flagged`; attribute `group` has `n_plates`,
`sigma`, `method`.
