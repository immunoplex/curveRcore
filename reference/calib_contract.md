# The data contract: the tables and columns the schema promises

The registry of every table the contract describes (a growing subset of
the schema), one row per column: its type, whether it is part of the
primary key and where, whether it may be empty, the version that added
it, the model or group it belongs to, and a description. It joins the
older
[`weights_contract()`](https://immunoplex.github.io/curveRcore/reference/weights_contract.md)
and
[`point_estimates_contract()`](https://immunoplex.github.io/curveRcore/reference/point_estimates_contract.md)
to the tables added in schema 0.9.0 (stored fit diagnostics and pattern
results, the card library, the schema ledger and the schema help notes).
The DDL is in the snapshot
([`calib_schema_sql()`](https://immunoplex.github.io/curveRcore/reference/calib_schema_sql.md));
a test keeps the two in step, and
[`check_schema()`](https://immunoplex.github.io/curveRcore/reference/check_schema.md)
checks a database against it.

## Usage

``` r
calib_contract(table = NULL)
```

## Arguments

- table:

  Optional table name (for example `"calib_diag_run"`) or several.

## Value

A data frame with `table`, `kind` (result, reference, ledger or help),
`column`, `type`, `key`, `key_position`, `nullable`, `added_in`,
`removed_in`, `scope`, `description` and `short` (the name used by the
older contract functions).

## See also

[`calib_contract_tables()`](https://immunoplex.github.io/curveRcore/reference/calib_contract_tables.md),
[`check_schema()`](https://immunoplex.github.io/curveRcore/reference/check_schema.md)

## Examples

``` r
head(calib_contract("calib_diag_run")[, c("column", "type", "nullable")])
#>                 column              type nullable
#> 1               run_id            bigint    FALSE
#> 2           project_id           integer    FALSE
#> 3      study_accession character varying    FALSE
#> 4 experiment_accession character varying    FALSE
#> 5           is_current           boolean    FALSE
#> 6           created_at       timestamptz    FALSE
```
