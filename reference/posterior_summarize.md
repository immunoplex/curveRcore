# Posterior summaries for samples on the grid

Posterior summaries for samples on the grid

## Usage

``` r
posterior_summarize(L, prior, grid, dilution = 1, probs = c(0.025, 0.5, 0.975))
```

## Arguments

- L:

  Likelihood matrix (samples x grid) from
  [`posterior_likelihood()`](https://immunoplex.github.io/curveRcore/reference/posterior_likelihood.md).

- prior:

  List `location`, `sd`, `zero_prob`.

- grid:

  Result of
  [`posterior_grid()`](https://immunoplex.github.io/curveRcore/reference/posterior_grid.md).

- dilution:

  Numeric vector, one per sample (or scalar).

- probs:

  Length-3 quantile levels.

## Value

Data frame: `post_mean`, `post_mean_below_lloq`, `post_q_lo`,
`post_q_med`, `post_q_hi`, `post_p_below_lloq` (dilution-corrected
concentrations; quantile `NA` and mean `NA` when the posterior runs into
the top of the grid, i.e. no upper bound is supported) and `post_status`
(`ok`, `no_data`, or `above_standards` when the signal lies above the
range of the standards, in which case the other columns are `NA`).
