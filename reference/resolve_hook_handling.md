# Resolve the Hook Handling Mode

`hook_handling` wins when it is set. When it is missing (NULL, NA or
empty) the legacy logical `apply_prozone` decides: TRUE -\> `"correct"`,
FALSE -\> `"none"`. Existing studies, which only carry `apply_prozone`,
therefore reproduce unchanged.

## Usage

``` r
resolve_hook_handling(hook_handling = NULL, apply_prozone = TRUE)
```

## Arguments

- hook_handling:

  Character scalar, one of
  [HOOK_HANDLING](https://immunoplex.github.io/curveRcore/reference/HOOK_HANDLING.md),
  or NULL/NA.

- apply_prozone:

  Logical. Legacy setting, used only when `hook_handling` is missing.

## Value

One of
[HOOK_HANDLING](https://immunoplex.github.io/curveRcore/reference/HOOK_HANDLING.md).
