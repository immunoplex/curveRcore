# Mean response and noise on the grid, for each curve draw

Mean response and noise on the grid, for each curve draw

## Usage

``` r
posterior_curve_matrices(
  model_name,
  draws,
  grid,
  noise_model = "constant",
  sigma_obs = NULL,
  sigma_add = NULL,
  cv = NULL,
  idx = seq_along(draws$a),
  is_log_response = TRUE
)
```

## Arguments

- model_name:

  One of the forward models of the package.

- draws:

  List of numeric vectors `a`, `b`, `c`, `d` (and `g` for the
  five-parameter models), one value per draw.

- grid:

  Result of
  [`posterior_grid()`](https://immunoplex.github.io/curveRcore/reference/posterior_grid.md).

- noise_model:

  `"constant"` or `"add_prop"`.

- sigma_obs, sigma_add, cv:

  Numeric vectors, one value per draw (the ones not needed by the noise
  model may be `NULL`).

- idx:

  Integer vector of the draws to use.

- is_log_response:

  Logical.

## Value

List `mu` and `sigma`, matrices with one row per used draw and one
column per grid point (the first column is the zero concentration).
