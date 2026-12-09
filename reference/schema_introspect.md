# Read the structure of a database

Introspects tables, columns, sequences, constraints, indexes, views,
functions and triggers of the managed schemas
([`schema_scope()`](https://immunoplex.github.io/curveRcore/reference/schema_scope.md)).
Read only: the queries run in a read-only transaction that is rolled
back.

## Usage

``` r
schema_introspect(con, scope = schema_scope())
```

## Arguments

- con:

  A DBI connection to PostgreSQL.

- scope:

  A list as returned by
  [`schema_scope()`](https://immunoplex.github.io/curveRcore/reference/schema_scope.md).

## Value

A list of data frames, class `"schema_structure"`.
