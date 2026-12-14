# The tables of the data contract

The tables of the data contract

## Usage

``` r
calib_contract_tables(kind = NULL)
```

## Arguments

- kind:

  Optional: keep only `"result"`, `"reference"`, `"ledger"` or `"help"`
  tables.

## Value

A data frame with `table`, `kind`, `n_columns`, `n_key_columns`,
`added_in` (the first version that has a column of it) and
`description`.

## See also

[`calib_contract()`](https://immunoplex.github.io/curveRcore/reference/calib_contract.md)

## Examples

``` r
calib_contract_tables()
#>                 table      kind n_columns n_key_columns added_in
#> 1       calib_weights    result        23             6      0.5
#> 2   calib_weights_fit    result        39             2      0.5
#> 3      calib_controls    result        35             3    0.7.0
#> 4     calib_standards    result        34             4      0.4
#> 5   control_reference reference        18             1    0.7.0
#> 6      calib_diag_run    result        25             1    0.9.0
#> 7    calib_diag_curve    result         7             3    0.9.0
#> 8  calib_diag_pattern    result        11             4    0.9.0
#> 9  calib_diag_finding    result        11             4    0.9.0
#> 10  calib_diag_action    result         7             5    0.9.0
#> 11   calib_diag_rules reference         7             1    0.9.0
#> 12    calib_diag_card reference        10             2    0.9.0
#> 13   calib_diag_topic reference         5             2    0.9.0
#> 14  schema_migrations    ledger        10             1    0.9.0
#> 15  calib_schema_help      help        15             1    0.9.0
#>                                                                description
#> 1                            Precision weights per sample (curveRweights).
#> 2                               One row per fitted precision-weight model.
#> 3                                Modelled estimates for each control well.
#> 4                   Modelled estimates for each calibrator, with recovery.
#> 5                     Assigned values and limits of the control materials.
#> 6          One row per evaluation of an experiment by the fit diagnostics.
#> 7  One row per curve and method of an evaluation, with the curve's detail.
#> 8                                   One row per curve, method and pattern.
#> 9      One row per curve, method and finding of the fit diagnostic report.
#> 10      One row per curve, method and action of the experiment's strategy.
#> 11                 One row per published rule version of the card library.
#> 12                              One row per rule version and pattern card.
#> 13                                One row per rule version and help topic.
#> 14                  One row per snapshot load or applied generated script.
#> 15                          Notes on the tables and columns of the schema.
```
