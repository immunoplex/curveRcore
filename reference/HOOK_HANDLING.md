# Hook (Prozone) Handling Modes

`"none"` (no correction, no masking), `"correct"` (the reflection of
[`correct_prozone()`](https://immunoplex.github.io/curveRcore/reference/correct_prozone.md);
kept so stored results reproduce) and `"mask"` (detect the hook and mask
the affected standard levels; see
[`detect_hook()`](https://immunoplex.github.io/curveRcore/reference/detect_hook.md)
and
[`hook_mask()`](https://immunoplex.github.io/curveRcore/reference/hook_mask.md)).

## Usage

``` r
HOOK_HANDLING
```

## Format

An object of class `character` of length 3.
