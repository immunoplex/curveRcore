# Low-End Handling Modes

`"none"` (no detection), `"flag"` (detect and record, change nothing;
the default) and `"mask"` (exclude the flagged wells from the fit, with
`exclusion_reason = "low_spike"`).

## Usage

``` r
LOW_END_HANDLING
```

## Format

An object of class `character` of length 3.
