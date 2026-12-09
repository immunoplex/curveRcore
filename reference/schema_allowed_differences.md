# Differences that are known, deliberate and listed, never silently ignored

A new database numbers its projects from 1; production's check requires
`project_id >= 16` because projects 1 to 15 predate the curve registry
(decision 50). The snapshot carries the first; the generator and the
drift test list the second as an allowed difference and name it in the
script header.

## Usage

``` r
schema_allowed_differences()
```

## Value

A data frame with `kind`, `schema`, `tbl`, `name` and `reason`.
