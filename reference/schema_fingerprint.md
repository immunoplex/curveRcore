# The structure fingerprint of a database

An md5 over the columns, constraints and indexes of the managed schemas.
A generated migration records it and checks it before changing anything,
so a script made for one database is not run blindly on another.

## Usage

``` r
schema_fingerprint(con, scope = schema_scope())
```

## Arguments

- con:

  A DBI connection to PostgreSQL.

- scope:

  A list as returned by
  [`schema_scope()`](https://immunoplex.github.io/curveRcore/reference/schema_scope.md).

## Value

A character string.
