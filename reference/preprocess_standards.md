# Full Preprocessing Pipeline for Standard Curve Data (mask-aware)

Applies concentration computation, hook (prozone) handling, blank
handling, and optional log10 response transform in the canonical order.

## Usage

``` r
preprocess_standards(
  data,
  antigen_settings,
  response_variable,
  independent_variable,
  is_log_response,
  blank_data = NULL,
  blank_option = "ignored",
  is_log_independent = TRUE,
  apply_prozone = TRUE,
  include_col = "included",
  response_adjustment = NULL,
  offset_delta = 0.001,
  hook_handling = NULL,
  hook_noise = NULL,
  hook_mask_sd = 1,
  hook_mask_max_levels = 0L,
  hook_n_params = 5L,
  low_end_handling = "none",
  low_end_args = list(),
  curve_col = "curve_id",
  verbose = FALSE
)
```

## Arguments

- data:

  Data frame of standards with a `dilution` column.

- antigen_settings:

  Named list with `standard_curve_concentration`.

- response_variable:

  Character. Response column name.

- independent_variable:

  Character. Concentration column name.

- is_log_response:

  Logical. Log10-transform the response?

- blank_data:

  Data frame of blanks, or NULL.

- blank_option:

  Character. Blank handling method.

- is_log_independent:

  Logical. Log10-transform concentration?

- apply_prozone:

  Logical. Deprecated in favour of `hook_handling`; used only when
  `hook_handling` is NULL (TRUE -\> `"correct"`, FALSE -\> `"none"`).

- include_col:

  Character. Name of the logical include/mask column on `data` and
  `blank_data`. Absent on a frame = all its rows are included.

- response_adjustment:

  List from
  [`compute_response_adjustment()`](https://immunoplex.github.io/curveRcore/reference/compute_response_adjustment.md)
  for the whole fit group (standards + controls + samples), or NULL to
  compute it from the standards alone.

- offset_delta:

  Numeric. `delta` used when `response_adjustment` is NULL.

- hook_handling:

  Character, one of
  [HOOK_HANDLING](https://immunoplex.github.io/curveRcore/reference/HOOK_HANDLING.md),
  or NULL (resolved from `apply_prozone` by
  [`resolve_hook_handling()`](https://immunoplex.github.io/curveRcore/reference/resolve_hook_handling.md)).

  - `"none"`: no correction, no masking.

  - `"correct"`:
    [`correct_prozone()`](https://immunoplex.github.io/curveRcore/reference/correct_prozone.md)
    reflection (the legacy behaviour).

  - `"mask"`:
    [`apply_hook_mask()`](https://immunoplex.github.io/curveRcore/reference/apply_hook_mask.md)
    on the raw response (plus the group offset) before any other step.
    Masked levels get `include_col = FALSE` and
    `exclusion_reason = "prozone"`; every later set-level statistic sees
    them as masked.

- hook_noise:

  Noise model for hook detection (see
  [`detect_hook()`](https://immunoplex.github.io/curveRcore/reference/detect_hook.md));
  NULL = pooled replicate SD. Used only with `"mask"`.

- hook_mask_sd:

  Numeric. Detection threshold in noise SDs (default 1).

- hook_mask_max_levels:

  Integer. Cap on levels masked per curve; 0 = no cap (default).

- hook_n_params:

  Integer. Parameters of the largest model to be fitted; sets the
  minimum-levels guard (default 5).

- low_end_handling:

  `"none"` (default here; the worker passes the cascade value, default
  `"flag"`), `"flag"` or `"mask"`: see
  [`apply_low_end()`](https://immunoplex.github.io/curveRcore/reference/apply_low_end.md).
  Runs on the model-space (log10, blank- and offset-adjusted) response
  of the standards, so only when `is_log_response` is TRUE; otherwise
  skipped.

- low_end_args:

  Named list of further
  [`detect_low_end()`](https://immunoplex.github.io/curveRcore/reference/detect_low_end.md)
  arguments (`low_end_sd`, `low_end_min_sd`, `low_end_levels`,
  `low_end_sides`, `low_end_max_per_curve`, `low_end_min_plates`).

- curve_col:

  Character. Curve column, so each curve of a multi-plate group is
  examined separately for a hook.

- verbose:

  Logical.

## Value

A named list:

- `data`:

  All standard rows, transformed, carrying `include_col`, the (log10)
  `concentration`, the model-space response, and `assay_response_raw`.

- `blanks`:

  All blank rows, transformed onto the standards' response floor,
  carrying `include_col`, the model-space response, and
  `assay_response_raw`; `NULL` when no `blank_data` was supplied.

- `antigen_fit_options`:

  Record of the options used.

- `derived_stats`:

  The set-level statistics computed from the included points:
  `blank_geomean`, `prozone_peak_response`, `prozone_logc_at_peak`,
  `response_floor`, `min_included_concentration`, `blank_centre`,
  `blank_value`, `response_offset`, `offset_delta`, `n_nonpositive`.

- `response_adjustment`:

  The adjustment used (with `response_floor` added); pass it to
  [`transform_sample_response()`](https://immunoplex.github.io/curveRcore/reference/transform_sample_response.md)
  for samples and controls.

- `low_end`, `low_end_assessment`:

  With `low_end_handling` flag or mask, the flagged wells and the
  per-curve assessment from
  [`apply_low_end()`](https://immunoplex.github.io/curveRcore/reference/apply_low_end.md);
  else NULL.

- `hook`:

  With `hook_handling = "mask"`, the per-curve summary from
  [`hook_mask()`](https://immunoplex.github.io/curveRcore/reference/hook_mask.md)
  (with attributes `rule_version`, `hook_mask_sd`,
  `hook_mask_max_levels`, `min_levels_kept`); otherwise NULL.

## Details

**Mask-aware contract.** An `include_col` logical column (default
`"included"`, `TRUE` = used in the fit, `FALSE` = masked) may be present
on `data` and `blank_data`. Every *set-level statistic* — the prozone
peak, the blank geometric mean, the adaptive log floor, and the
minimum-concentration anchor — is computed from the **included** rows
only. The resulting transforms are then applied to **all** rows, so
masked points land on the same axes as the fitted points without ever
influencing them. If the column is absent, every row is treated as
included and the output is identical to the pre-mask behaviour (backward
compatible).

The function does **not** drop masked rows; downstream fitters are
expected to receive only the included subset (e.g.
`pp$data[pp$data$included, ]`), which keeps the fit byte-identical to a
fit that never saw the masked rows.

Both frames retain a pristine `assay_response_raw` column (the response
before prozone/blank/log), so callers can persist the raw and
model-space responses side by side.

**Blanks are never subtracted automatically.** With the default
`blank_option = "ignored"` the standard responses are left untouched;
the returned `blanks` frame is transformed for display/persistence only
and is *not* subtracted from the standards. Subtraction happens **only**
when the caller explicitly selects `"subtracted"`, `"subtracted_3x"`, or
`"subtracted_10x"` (which subtract 1x/3x/10x the *included*-blank
geometric mean), or adds the blank mean as a point via `"included"`. The
returned blanks are always the raw and model-space blank responses,
never a subtracted quantity.

**Values \<= 0 (log response).** One rule, shared with the controls and
test samples via `response_adjustment` (see
[`compute_response_adjustment()`](https://immunoplex.github.io/curveRcore/reference/compute_response_adjustment.md)):
if every included calibrator, control and test-sample response is \> 0
nothing changes; otherwise the offset `-min + delta` is added to every
value before log10, so every well is kept. Blanks never decide the
offset. When `response_adjustment` is NULL it is computed from the
standards alone.
