# Create Study-Level Fitting Parameters

Constructs the study-wide settings that control data preprocessing.

## Usage

``` r
new_study_params(
  is_log_response = TRUE,
  is_log_independent = TRUE,
  apply_prozone = TRUE,
  blank_option = "ignored",
  persist_draws = FALSE,
  bayes_single_plate = FALSE,
  noise_model = "constant",
  hook_handling = NULL,
  hook_mask_sd = 1,
  hook_mask_max_levels = 0L
)
```

## Arguments

- is_log_response:

  Logical. Log10-transform the assay response? Default TRUE.

- is_log_independent:

  Logical. Log10-transform the concentration? Default TRUE.

- apply_prozone:

  Logical. Legacy prozone (hook effect) correction flag. Used only when
  `hook_handling` is NULL: TRUE -\> `"correct"`, FALSE -\> `"none"`.
  Default TRUE.

- blank_option:

  Character. Blank handling method. One of `"ignored"`, `"included"`,
  `"subtracted"`, `"subtracted_3x"`, `"subtracted_10x"`. Default
  `"ignored"`.

- persist_draws:

  Logical. If TRUE, the fitting engine persists the full posterior
  (Bayesian) or asymptotic-MVN (frequentist) parameter draws to
  `calib_draws`. Heavy output; default FALSE. Gate only — the light
  `calib_hyperparam`/`calib_fit_diag` tables are always written.

- bayes_single_plate:

  Logical. Bayesian only. If TRUE, each plate is fit independently
  (N_plates = 1, no cross-plate pooling) instead of as one multiplate
  hierarchy. Default FALSE (multiplate pooling). The frequentist engine
  is always per-plate and ignores this flag.

- noise_model:

  Character. Response noise model, one of
  [NOISE_MODELS](https://immunoplex.github.io/curveRcore/reference/NOISE_MODELS.md):
  `"constant"` (default) or `"add_prop"` (additive + proportional; see
  [`noise_sd()`](https://immunoplex.github.io/curveRcore/reference/noise_sd.md)).
  Opt-in; recommended for absorbance (ELISA).

- hook_handling:

  Character, one of
  [HOOK_HANDLING](https://immunoplex.github.io/curveRcore/reference/HOOK_HANDLING.md),
  or NULL (resolved from `apply_prozone`). See
  [`preprocess_standards()`](https://immunoplex.github.io/curveRcore/reference/preprocess_standards.md).

- hook_mask_sd:

  Numeric \> 0. Hook detection threshold in noise SDs (default 1). Used
  with `hook_handling = "mask"`.

- hook_mask_max_levels:

  Integer \>= 0. Most standard levels masked per curve; 0 = no cap
  (default).

## Value

A named list of class `study_params`.
