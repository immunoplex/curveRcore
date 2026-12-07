# Likelihood of each sample on the grid, averaged over curve draws

Student-t observation error. Rows with a missing response are `NA`.

## Usage

``` r
posterior_likelihood(y, mu, sigma, nu, noise_factor = 1)
```

## Arguments

- y:

  Numeric vector of observed responses (fitting scale), one per sample.

- mu, sigma:

  Matrices from
  [`posterior_curve_matrices()`](https://immunoplex.github.io/curveRcore/reference/posterior_curve_matrices.md).

- nu:

  Numeric, degrees of freedom: one per draw (rows of `mu`) or a scalar.

- noise_factor:

  Numeric scalar \>= 0, multiplies `sigma`.

## Value

Matrix, samples x grid points.
