# Fit the group prior (and the sample noise factor) to a fit group

Uses the plug-in (mean over draws) mean response and noise of each
plate; the prior is a point mass at zero with probability `zero_prob`
plus a lognormal on the grid. The noise factor `k` is at least 1 and at
most `noise_max`.

## Usage

``` r
posterior_fit_prior(
  plates,
  nu,
  grid,
  zero_prob = 0.05,
  prior = NULL,
  fit_noise = TRUE,
  noise_max = 4,
  maxit = 150L
)
```

## Arguments

- plates:

  List with one element per plate: `y` (responses of the samples)
  `dilution` (optional, one per sample) and `mu_bar`, `sigma_bar` (grid
  vectors, first element zero concentration).

- nu:

  Numeric scalar, degrees of freedom of the error (median over draws).

- grid:

  Result of
  [`posterior_grid()`](https://immunoplex.github.io/curveRcore/reference/posterior_grid.md).

- zero_prob:

  Probability of exactly zero, fixed. Default 0.05.

- prior:

  Optional list `location`, `sd` (log10) to hold the prior fixed
  (borrowed from a stored record); then only the noise factor is fitted.

- fit_noise:

  Logical; fit the noise factor (otherwise it is 1).

- noise_max:

  Upper limit of the noise factor.

- maxit:

  Iteration limit of the optimiser.

## Value

List `location`, `sd`, `zero_prob`, `noise_factor`, `n_samples`.
