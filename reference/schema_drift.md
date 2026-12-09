# Compare a database with the snapshot (the drift test)

Introspects the database and a scratch database that was loaded from the
snapshot (with psql, on the same server) and reports every difference in
tables, columns, types, defaults, nullability, identity, sequences,
constraints, indexes, views, functions and triggers. It changes nothing.

## Usage

``` r
schema_drift(
  con,
  target_con,
  allowed = schema_allowed_differences(),
  error = FALSE
)
```

## Arguments

- con:

  A DBI connection to the database to check.

- target_con:

  A DBI connection to the scratch database loaded from the snapshot.

- allowed:

  A data frame as returned by
  [`schema_allowed_differences()`](https://immunoplex.github.io/curveRcore/reference/schema_allowed_differences.md).

- error:

  If `TRUE`, stop when there is any difference.

## Value

A data frame with `kind`, `object`, `status` and `detail`, class
`"schema_drift"`; zero rows means no drift.

## Details

`status` is `"missing"` (in the snapshot, not in the database),
`"extra"` (in the database, not in the snapshot; never dropped by the
generator) or `"different"`. Differences listed in
[`schema_allowed_differences()`](https://immunoplex.github.io/curveRcore/reference/schema_allowed_differences.md)
are not counted; they are returned in the attribute `allowed`.
