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
  noise_max = POSTERIOR_NOISE_MAX,
  maxit = 150L,
  sd_max = 3,
  sd_min = 0.1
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

  Upper limit of the noise factor (default
  [POSTERIOR_NOISE_MAX](https://immunoplex.github.io/curveRcore/reference/POSTERIOR_NOISE_MAX.md),
  7).

- maxit:

  Iteration limit of the optimiser.

- sd_max, sd_min:

  Limits of the spread (SD, log10) of the fitted prior. On the
  concentration grid (about 8 log10 units wide) a spread of 3 or more is
  already flat, so larger values cannot be told apart; on real data
  without a bound the fit ran to the optimiser's limit (SD 20) with a
  location far outside the grid. The fitted location is also kept inside
  the range of the grid. A fitted spread at `sd_max` means that the
  samples of the group do not support a narrower assumption.

## Value

List `location`, `sd`, `zero_prob`, `noise_factor`, `n_samples`.
