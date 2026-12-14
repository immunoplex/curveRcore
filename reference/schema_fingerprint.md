# The structure fingerprint of a database

An md5 over the columns (name, type, nullability, default), the
constraints (name, kind, columns, referenced table and columns) and the
indexes (name, table, uniqueness, columns) of the managed schemas. A
generated migration records it and checks it before changing anything,
so a script made for one database is not run blindly on another. It does
not include the text of check expressions, view and function bodies,
which PostgreSQL writes differently from one server version to another;
[`schema_drift()`](https://immunoplex.github.io/curveRcore/reference/schema_drift.md)
compares those.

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
