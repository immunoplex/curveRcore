# Prior-based posterior summaries for one fit group

Convenience wrapper over the pieces above, for one fit group of plates
that share the population-level noise (as in the Bayesian engine).

## Usage

``` r
posterior_group(
  plates,
  pop,
  model_name,
  grid,
  noise_model = "constant",
  is_log_response = TRUE,
  zero_prob = 0.05,
  prior = NULL,
  min_samples = 20L,
  n_draws = 300L,
  fit_noise = TRUE,
  noise_max = POSTERIOR_NOISE_MAX,
  seed = 1L,
  default_prior = TRUE
)
```

## Arguments

- plates:

  List, one per plate: `y`, `dilution`, `draws` (list `a`..`d`, `g`).

- pop:

  List `sigma_obs`, optional `sigma_add`, `cv`, and `nu` (vectors, one
  value per draw).

- model_name, noise_model, is_log_response:

  As in
  [`posterior_curve_matrices()`](https://immunoplex.github.io/curveRcore/reference/posterior_curve_matrices.md).

- grid:

  Result of
  [`posterior_grid()`](https://immunoplex.github.io/curveRcore/reference/posterior_grid.md).

- zero_prob:

  Fixed probability of zero.

- prior:

  Optional stored prior (`location`, `sd`) to borrow (Tier 2).

- min_samples:

  Fewer usable samples than this and no borrowed prior: the default
  prior is used (`prior_source = "default"`, see
  [`posterior_default_prior()`](https://immunoplex.github.io/curveRcore/reference/posterior_default_prior.md)),
  or, with `default_prior = FALSE`, no prior-based columns
  (`prior_source = "none"`).

- n_draws:

  Number of draws used.

- fit_noise:

  Fit the noise factor.

- noise_max:

  Upper bound of the group noise factor (default
  [POSTERIOR_NOISE_MAX](https://immunoplex.github.io/curveRcore/reference/POSTERIOR_NOISE_MAX.md)).

- seed:

  Integer seed for the draw selection.

- default_prior:

  Logical; use
  [`posterior_default_prior()`](https://immunoplex.github.io/curveRcore/reference/posterior_default_prior.md)
  in that case. Default TRUE.

## Value

List: `samples` (list of data frames, one per plate, with the `post_*`
columns and the prior stamp `prior_*`, `noise_factor`) and `prior`.
