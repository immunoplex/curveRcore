# Detect the Hook (Prozone) on Each Standard Curve

Applies steps 1-3 of the hook rule to every curve in `data` (one fit
group: several plates or curves may be passed together; they share the
noise).

## Usage

``` r
detect_hook(
  data,
  response_variable,
  is_log_response = TRUE,
  noise = NULL,
  hook_mask_sd = 1,
  curve_col = "curve_id",
  dilution_col = "dilution",
  include_col = "included",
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

- curve_col:

  Character. Curve identifier column (absent = one curve).

- dilution_col:

  Character. Dilution factor column; smaller = more concentrated.

- include_col:

  Character. Logical include column (absent = all rows).

- offset:

  Numeric. Response offset added before log10 (the group's
  `response_adjustment$offset`; 0 when every response is positive).

- replicate_levels:

  Integer. Levels pooled per curve for the replicate-SD fallback,
  counted from the peak downward (default 3; `Inf` = all levels at or
  below the peak).

## Value

A data frame with one row per curve: `curve_id`, `n_levels`, `peak_rank`
(1 = most concentrated level), `peak_dilution`, `peak_response`
(detection scale), `sd_peak`, `sd_source` (`"model"`, `"replicate"` or
`"none"`), `max_drop_sd` (largest drop below the peak, in SDs),
`n_affected`, `hook_detected`, and the list column `affected_dilutions`
(the dilutions of the levels to mask, before guards).

## Details

**Levels.** Only included rows with a finite response and dilution count
(manual masks are honoured). Level means are taken per distinct
dilution, ordered from most concentrated (smallest dilution factor) to
least. The peak is the level with the highest mean.

**Noise at the peak.** With `noise` supplied (the group noise model,
best estimated from
[`hook_noise_rows()`](https://immunoplex.github.io/curveRcore/reference/hook_noise_rows.md)
so the hook cannot inflate it), the SD is
[`noise_sd()`](https://immunoplex.github.io/curveRcore/reference/noise_sd.md)
evaluated at the peak mean (`sd_source = "model"`). Without it, the
pooled within-level replicate SD is used (`sd_source = "replicate"`),
pooled over the whole group from the peak level and the
`replicate_levels - 1` levels just below each curve's peak. The window
is kept near the peak on purpose: on a log10 response the low-signal
levels are far noisier, and pooling them makes the SD too large to see
any hook. The fallback needs replicate wells: with one well per level
(as on many multiplex plates) there is no replicate SD,
`sd_source = "none"` and nothing is detected, so callers should pass the
group noise model. On project data with duplicate wells the fallback
agreed with the model-noise detection on 73 of 76 curves (same depth).

**Detection.** A level more concentrated than the peak is affected when
it falls more than `hook_mask_sd` SDs below the peak. A dip within the
noise is not a hook. `n_affected` is the measured amount to mask: every
level from the most concentrated through the least concentrated affected
level.
