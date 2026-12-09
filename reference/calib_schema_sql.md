# The text of the installed schema snapshot

The snapshot is the single source of the database schema:
`core_schema.sql` (projects, the raw assay tables, the curve registry,
the settings functions and views) then `calib_schema.sql` (the `calib_*`
tables). Both are required and are loaded in that order with psql. A new
installation normally takes the files from the release, which carries
checksums; this is a convenience.

## Usage

``` r
calib_schema_sql(which = c("both", "calib", "core"))
```

## Arguments

- which:

  `"calib"`, `"core"` or `"both"` (default; core first).

## Value

A character vector of lines.

## Examples

``` r
length(calib_schema_sql("calib"))
#> [1] 937
```
