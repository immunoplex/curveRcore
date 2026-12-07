# Default prior for a group with no stored record and too few samples

The prior is wide and sits a fixed distance above the LLOQ: lognormal
with location `log10(LLOQ) + log10(dilution) + 0.65` and SD 2.0 (log10),
plus the fixed point mass at zero. Chosen from stored results of 25
projects (1,752 groups): over held-out projects it had the highest mean
per-sample likelihood of the candidates tried, and in simulation (true
group location from 2 below to 3.5 above the LLOQ) the 95% intervals
covered 97.7% of the true values. It is used only when a group has no
stored prior and fewer than `min_samples` samples; a group with enough
samples fits its own prior. Evidence:
dev/curve_ends_guides/FINDINGS_fallback_prior_2026-12-07.md in
i-spi-refactor.

## Usage

``` r
posterior_default_prior(
  lloq_log10,
  dilution = 1,
  offset = POSTERIOR_DEFAULT_OFFSET,
  sd = POSTERIOR_DEFAULT_SD,
  zero_prob = 0.05
)
```

## Arguments

- lloq_log10:

  Numeric scalar, log10 LLOQ (pre-dilution).

- dilution:

  Numeric vector of the samples' dilution factors (default 1); the
  median of `log10(dilution)` shifts the location, because the prior
  acts on dilution-corrected concentration.

- offset, sd:

  Location offset above the LLOQ and SD, both log10.

- zero_prob:

  Fixed probability of exactly zero.

## Value

List `location`, `sd`, `zero_prob`.
