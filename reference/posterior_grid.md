# Concentration grid for the posterior calculation

Concentration grid for the posterior calculation

## Usage

``` r
posterior_grid(lloq_log10, top_log10, n = 300L, floor_below = 5, above_top = 1)
```

## Arguments

- lloq_log10:

  Numeric scalar, log10 LLOQ (pre-dilution).

- top_log10:

  Numeric scalar, log10 of the highest standard concentration.

- n:

  Number of log10 grid points (a point at exactly zero is added).

- floor_below:

  Grid starts this many log10 units below the LLOQ.

- above_top:

  Grid ends this many log10 units above the top standard.

## Value

List: `g` (log10 grid), `x` (concentrations, first element 0), `below`
(logical, `x` below the LLOQ; the zero point counts as below),
`lloq_log10`, `top_log10`.
