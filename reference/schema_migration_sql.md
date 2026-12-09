# Write a migration script that brings a database to the snapshot

Introspects the database (`con`) and a scratch database loaded from the
snapshot with psql on the same server (`target_con`), and writes **one
script** for a person to read and run with `psql -v ON_ERROR_STOP=1 -f`.
This function executes nothing.

## Usage

``` r
schema_migration_sql(
  con,
  target_con,
  file = NULL,
  allowed = schema_allowed_differences(),
  snapshot_files = NULL
)
```

## Arguments

- con:

  A DBI connection to the database to check.

- target_con:

  A DBI connection to the scratch database loaded from the snapshot.

- file:

  Optional path; the script is written there (LF line ends).

- allowed:

  A data frame as returned by
  [`schema_allowed_differences()`](https://immunoplex.github.io/curveRcore/reference/schema_allowed_differences.md).

- snapshot_files:

  Optional character vector of the snapshot files that were loaded into
  `target_con`; their names and SHA-256 are recorded in the header.

## Value

The script as one string, class `"schema_migration"`, with attributes
`n_executable`, `n_review` and `review` (a data frame). Invisibly
written to `file` when given.

## Details

What the script contains (design note, section 4):

- **Executable, in one transaction:** missing sequences, functions,
  tables, columns, defaults, constraints (each preceded by a check that
  existing rows satisfy it), indexes, views and triggers; a loosened
  `NOT NULL`.

- **REVIEW blocks (commented SQL with an explanation):** a type change,
  a `NOT NULL` on an existing column, a column that needs a backfill, a
  changed constraint, index or sequence, an identity column added to an
  existing table, a view whose columns changed.

- **Only reported:** objects in the database that are not in the
  snapshot ("extra"). They are never dropped.

- **A precondition** that the database's structure fingerprint is the
  one the script was generated against.

Every object statement is idempotent, so a second run changes nothing,
and generating again after the script is applied gives an empty script.
