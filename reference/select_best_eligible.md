# Select the Best Eligible Model

Given per-model eligibility assessments and a named vector of ranking
scores, identifies the best eligible model. If no model passes all
gates, falls back to the model with the widest dynamic range among
converged models and records `fallback = TRUE` in the selection.

## Usage

``` r
select_best_eligible(
  assessments,
  ranking_scores,
  criterion = "AIC+eligibility",
  higher_is_better = FALSE,
  tie_threshold = NULL,
  tie_pointwise = NULL,
  tie_se_mult = 2,
  n_params = NULL
)
```

## Arguments

- assessments:

  Named list of
  [`assess_model_eligibility()`](https://immunoplex.github.io/curveRcore/reference/assess_model_eligibility.md)
  outputs, one entry per model name.

- ranking_scores:

  Named numeric vector. For AIC: the AIC value (lower is better, so
  provide as-is – this function finds the minimum). For LOO: the elpd
  value (higher is better – provide with `higher_is_better = TRUE`).

- criterion:

  Character. Label stored in the returned selection object, e.g.
  `"AIC+eligibility"` or `"LOO+eligibility"`.

- higher_is_better:

  Logical. If TRUE, higher `ranking_scores` are preferred (use for LOO
  elpd). Default FALSE (use for AIC).

- tie_threshold:

  Numeric or NULL (default: no tie rule). When set, an eligible model
  whose score is within `tie_threshold` of the best eligible score
  counts as tied with it, and among tied models the one with the fewest
  parameters is chosen (then the better score). On the score's own
  scale: elpd units for LOO (curveRbayes uses 4), AIC units for AIC.

- tie_pointwise:

  Named list (by model) of pointwise score contributions (for LOO: each
  observation's elpd), or NULL. When given, a model also counts as tied
  when its gap to the best is within `tie_se_mult` standard errors of
  the paired difference, `sqrt(n) * sd(pointwise_m - pointwise_best)`
  (the standard error `loo::loo_compare()` reports).

- tie_se_mult:

  Numeric. Standard errors for the paired-difference tie test. Default
  2.

- n_params:

  Named integer vector (by model) of parameter counts, or NULL to use
  [`model_n_params()`](https://immunoplex.github.io/curveRcore/reference/model_n_params.md).

## Value

A named list with:

- best_model_name:

  Character, or NA if no model converged.

- criterion:

  Character label.

- fallback:

  Logical. TRUE if no eligible model existed.

- fallback_reason:

  Character. Describes why fallback occurred.

- assessments:

  The full list of
  [`assess_model_eligibility()`](https://immunoplex.github.io/curveRcore/reference/assess_model_eligibility.md)
  outputs.

- eligible_models:

  Character vector of eligible model names.

- best_by_score:

  The top-scoring eligible model (before the tie rule; equals
  `best_model_name` without it).

- tied_models:

  Models tied with `best_by_score` (including it); NULL without the tie
  rule.

- tie_table:

  Data frame: `model_name`, `score`, `gap`, `se_gap`, `n_params`,
  `tied`; NULL without the tie rule.

## Details

This function is the shared selection layer used by both curveRfreq
(ranking by AIC) and curveRbayes (ranking by LOO elpd). The
`aic_selection` or `loo_selection` objects computed by the
framework-specific functions are passed through unchanged and augmented
with eligibility information.

## Tie rule (parsimony)

A ranking score separates models only when the difference is larger than
its own uncertainty. For LOO, differences in elpd below about 4 are
small and their normal-approximation standard error is unreliable
(Sivula, Magnusson, Matamoros & Vehtari 2022; Vehtari, Gelman & Gabry
2017), and a difference within 2 standard errors is not resolved.
Picking the top score among such "virtual ties" lets Monte Carlo noise
choose the model. With the tie rule the simplest tied model is chosen
instead, the way AIC's parameter penalty favours the simpler of two
models that fit equally well. The rule only ever moves the choice to a
model with fewer parameters.
