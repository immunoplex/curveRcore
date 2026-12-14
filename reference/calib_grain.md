# The declared grain of every table: the basis rule

**`curve_id` of `curve_lookup` is the basis of every per-fit result.** A
table that holds a result about a fit is keyed by `curve_id` (and by
`method` where a curve has more than one fit). Nothing is stored at a
broader grain, with ONE reviewed exception (`calib_diag_group`, 0.11.0:
the part shared by a fit group, stored once), and nothing recreates
`curve_lookup` or copies its columns. This function returns the grain
declared for every table of the schema snapshot; a test fails when a
table has no declared grain, when a table declared per curve lacks
`curve_id` (or `method`), when a table with a `curve_id` column is
declared an exemption, when the foreign key to `curve_lookup` differs
from what is recorded, when a table copies a column of `curve_lookup`
that is not recorded, and when the declaration changes without the
pinned digest in the test changing in the same commit.

## Usage

``` r
calib_grain()
```

## Value

A data frame with `table`, `grain`, `fk_to_lookup`, `copies_lookup`
(columns of `curve_lookup`, other than `curve_id` and `created_at`, that
the table also holds) and `reason`.

## Details

Moving away from `curve_id` as the basis is a major act. It needs a
reviewed edit of the declaration, a "Contract change" section in
`NEWS.md` and a version number that marks it.

## Grains

`basis` is `curve_lookup` itself; `curve` is one row per `curve_id`;
`curve_method` is one row per `curve_id` and `method`; `group_method` is
one row per `multiplate_group_id`, `method` and fit job (the fit unit),
a result shared by the curves fitted together and stored once
(`calib_diag_group`, 0.11.0, the one reviewed exception); `exempt` is
not a per-fit result (the run header, the card library, settings, the
ledger, the raw assay tables), with the reason given.

## Foreign keys

`fk_to_lookup` is `"declared"` when the snapshot has a foreign key from
`curve_id` to `curve_lookup`, and `"none today"` when the column exists
without one. Nine tables are recorded as `"none today"`; this is a
record, not a decision to leave them so. Adding the keys is a separate
change that needs a check of the production data first.

## See also

[`calib_contract()`](https://immunoplex.github.io/curveRcore/reference/calib_contract.md)

## Examples

``` r
table(calib_grain()$grain)
#> 
#>        basis        curve curve_method       exempt group_method 
#>            1            1           18           29            1 
calib_grain()[calib_grain()$grain == "exempt", c("table", "reason")][1:3, ]
#>                 table
#> 21 annotation_analyte
#> 22   annotation_level
#> 23   annotation_order
#>                                                                                    reason
#> 21 Raw assay table: keyed by plate, sample or study; the curve registry is built from it.
#> 22 Raw assay table: keyed by plate, sample or study; the curve registry is built from it.
#> 23 Raw assay table: keyed by plate, sample or study; the curve registry is built from it.
```
