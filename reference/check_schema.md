# Check a database against the contract and against what a program uses

For a dependent (the worker, the app, the pattern package): checks that
every table and column it declares exists in the database, and, where
the data contract describes the table, that the column has the type and
the nullability the contract gives. With `uses = NULL` it checks every
table of the contract. It reads only. Declare what a program uses as a
named list: the table (optionally `"schema.table"`; the schema defaults
to `madi_results`) mapped to a character vector of column names; a
*named* vector gives the type expected for a column that the contract
does not describe, for example `c(curve_id = "bigint")`.

## Usage

``` r
check_schema(con, uses = NULL, error = TRUE)
```

## Arguments

- con:

  A DBI connection to PostgreSQL.

- uses:

  A named list as described, or `NULL` for the whole contract.

- error:

  If `TRUE` (default), stop when anything is wrong.

## Value

A data frame of problems (`table`, `column`, `problem`), invisibly when
empty; class `"schema_check"`.

## See also

[`calib_contract()`](https://immunoplex.github.io/curveRcore/reference/calib_contract.md),
[`schema_drift()`](https://immunoplex.github.io/curveRcore/reference/schema_drift.md)
