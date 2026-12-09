# Report the schema state of a database

Read only. Reports the calib schema version recorded in the database,
the version this package expects, whether the database is compatible
(its version is at least the package's), the rows of the schema ledger
when there is one, and the database's structure fingerprint. With a
scratch database loaded from the snapshot (`target_con`, on the same
server) it also compares the fingerprints.

## Usage

``` r
schema_status(con, target_con = NULL)
```

## Arguments

- con:

  A DBI connection to PostgreSQL.

- target_con:

  Optional connection to a scratch database loaded from the snapshot.

## Value

A list of class `"schema_status"`.

## See also

[`schema_drift()`](https://immunoplex.github.io/curveRcore/reference/schema_drift.md),
[`schema_migration_sql()`](https://immunoplex.github.io/curveRcore/reference/schema_migration_sql.md)
