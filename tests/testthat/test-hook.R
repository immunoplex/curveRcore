# Hook (prozone) detection and masking, on simulated curves with a known truth.

# One curve: `n_levels` two-fold dilutions (most concentrated first), duplicate
# wells, a sigmoid on log10(response) that peaks at level depth + 1; the
# `depth` most concentrated levels fall `step` log10 units per level below it.
sim_curve <- function(depth = 0, n_levels = 10, step = 0.15, sd = 0.02,
                      curve_id = 1, reps = 2, seed = 1, log_scale = TRUE) {
  set.seed(seed)
  dil <- 10 * 2^(0:(n_levels - 1))
  x   <- log10(1 / dil)
  mu  <- 2 + 2.5 / (1 + exp(-3 * (x - min(x) - 1.2)))  # rising with concentration
  pk  <- depth + 1L
  if (depth > 0) {
    mu[seq_len(depth)] <- mu[pk] - step * (pk - seq_len(depth))
  }
  d <- data.frame(curve_id = curve_id, dilution = rep(dil, each = reps),
                  mu = rep(mu, each = reps))
  d$mfi <- if (log_scale) 10^(d$mu + stats::rnorm(nrow(d), 0, sd))
           else d$mu * 1000 + stats::rnorm(nrow(d), 0, sd)
  d$included <- TRUE
  d$mu <- NULL
  d
}
const_noise <- list(noise_model = "constant", sigma = 0.02)

test_that("resolve_hook_handling maps the legacy flag and validates", {
  expect_equal(resolve_hook_handling(NULL, TRUE), "correct")
  expect_equal(resolve_hook_handling(NULL, FALSE), "none")
  expect_equal(resolve_hook_handling(NA, FALSE), "none")
  expect_equal(resolve_hook_handling("", TRUE), "correct")
  expect_equal(resolve_hook_handling(" Mask ", TRUE), "mask")
  expect_equal(resolve_hook_handling("none", TRUE), "none")
  expect_error(resolve_hook_handling("cap", TRUE), "hook_handling must be one of")
})

test_that("detect_hook finds the true depth (0-3 levels)", {
  for (h in 0:3) {
    d  <- sim_curve(depth = h, seed = 10 + h)
    hk <- detect_hook(d, "mfi", noise = const_noise)
    expect_equal(hk$peak_rank, h + 1L, info = paste("depth", h))
    expect_equal(hk$n_affected, h, info = paste("depth", h))
    expect_equal(hk$hook_detected, h > 0, info = paste("depth", h))
    expect_equal(hk$sd_source, "model")
    expect_equal(sort(hk$affected_dilutions[[1]]), sort(unique(d$dilution))[seq_len(h)])
  }
})

test_that("a dip within the noise is not a hook", {
  d  <- sim_curve(depth = 1, step = 0.005, sd = 0.001, seed = 3)
  hk <- detect_hook(d, "mfi", noise = const_noise)       # SD 0.02 >> 0.005 dip
  expect_false(hk$hook_detected)
  expect_equal(hk$n_affected, 0L)
  # The same dip with a 2-SD threshold and tiny noise is a hook.
  hk2 <- detect_hook(d, "mfi", noise = list(noise_model = "constant", sigma = 0.001),
                     hook_mask_sd = 2)
  expect_true(hk2$hook_detected)
})

test_that("measured amount masks through the least concentrated affected level", {
  # Level 1 recovers to within noise of the peak, level 2 is clearly low:
  # both are masked (top down through level 2).
  d <- sim_curve(depth = 2, sd = 0.001, seed = 4)
  top <- min(d$dilution)
  pk_resp <- stats::median(d$mfi[d$dilution == sort(unique(d$dilution))[3]])
  d$mfi[d$dilution == top] <- pk_resp * 0.999
  hk <- detect_hook(d, "mfi", noise = const_noise)
  expect_equal(hk$n_affected, 2L)
})

test_that("add_prop noise on the raw response scale", {
  d  <- sim_curve(depth = 2, step = 0.3, sd = 5, seed = 5, log_scale = FALSE)
  nz <- list(noise_model = "add_prop", sigma_add = 5, cv = 0.03)
  hk <- detect_hook(d, "mfi", is_log_response = FALSE, noise = nz)
  expect_equal(hk$n_affected, 2L)
  expect_equal(hk$sd_peak,
               noise_sd(hk$peak_response, "add_prop", sigma_add = 5, cv = 0.03,
                        is_log_response = FALSE))
  # A huge CV hides the hook.
  hk0 <- detect_hook(d, "mfi", is_log_response = FALSE,
                     noise = list(noise_model = "add_prop", sigma_add = 5, cv = 0.5))
  expect_false(hk0$hook_detected)
})

test_that("without a noise model the pooled replicate SD is used", {
  d  <- sim_curve(depth = 2, seed = 6)
  hk <- detect_hook(d, "mfi")
  expect_equal(hk$sd_source, "replicate")
  expect_true(is.finite(hk$sd_peak) && hk$sd_peak > 0)
  expect_equal(hk$n_affected, 2L)
  # No replicates at all: no SD, nothing detected.
  d1 <- d[!duplicated(d$dilution), ]
  hk1 <- detect_hook(d1, "mfi")
  expect_equal(hk1$sd_source, "none")
  expect_false(hk1$hook_detected)
})

test_that("the replicate window counts levels from the peak downward", {
  d <- sim_curve(depth = 1, seed = 17)
  lv <- sort(unique(d$dilution))
  # Make the levels far below the peak very noisy: the window keeps them out.
  low <- d$dilution %in% lv[6:10]
  d$mfi[low] <- d$mfi[low] * rep(c(0.2, 5), length.out = sum(low))
  near <- detect_hook(d, "mfi", replicate_levels = 3)
  all  <- detect_hook(d, "mfi", replicate_levels = Inf)
  expect_lt(near$sd_peak, all$sd_peak)
  expect_true(near$hook_detected)
  expect_false(all$hook_detected)
  expect_error(detect_hook(d, "mfi", replicate_levels = 0))
})

test_that("wells with a missing response are dropped, not averaged in", {
  d <- sim_curve(depth = 2, seed = 18)
  lv <- sort(unique(d$dilution))
  d$mfi[d$dilution == lv[5]] <- NA                   # a whole level missing
  d$mfi[which(d$dilution == lv[2])[1]] <- NA         # one well of a hooked level
  hk <- detect_hook(d, "mfi", noise = const_noise)
  expect_equal(hk$n_levels, 9L)
  expect_equal(hk$n_affected, 2L)
  out <- hook_mask(d, hk, response_variable = "mfi")
  hooked <- out$dilution %in% lv[1:2]
  expect_true(all(!out$included[hooked & is.finite(out$mfi)]))
  expect_true(all(out$exclusion_reason[hooked & is.finite(out$mfi)] == "prozone"))
  # The empty well and the empty level are not touched by the rule.
  expect_true(all(out$included[is.na(out$mfi)]))
  expect_true(all(out$exclusion_reason[is.na(out$mfi)] == "none"))
})

test_that("hook_noise_rows keeps the peak and the less concentrated levels", {
  d <- sim_curve(depth = 2, seed = 7)
  r <- hook_noise_rows(d, "mfi")
  expect_equal(sort(unique(r$dilution)), sort(unique(d$dilution))[3:10])
})

test_that("hook_mask masks the affected rows with reason 'prozone'", {
  d  <- sim_curve(depth = 2, seed = 8)
  out <- hook_mask(d, detect_hook(d, "mfi", noise = const_noise))
  top2 <- sort(unique(d$dilution))[1:2]
  expect_true(all(!out$included[out$dilution %in% top2]))
  expect_true(all(out$exclusion_reason[out$dilution %in% top2] == "prozone"))
  expect_true(all(out$included[!out$dilution %in% top2]))
  expect_true(all(out$exclusion_reason[!out$dilution %in% top2] == "none"))
  s <- attr(out, "hook_summary")
  expect_equal(s$n_masked, 2L)
  expect_equal(s$guard, "none")
  expect_false(s$unresolved)
  expect_equal(attr(s, "rule_version"), HOOK_RULE_VERSION)
})

test_that("manual masks are honoured and never undone", {
  d <- sim_curve(depth = 2, seed = 9)
  lv <- sort(unique(d$dilution))
  d$included[d$dilution == lv[1]] <- FALSE          # user masked the top level
  d$included[d$dilution == lv[8]] <- FALSE          # and one low level
  hk <- detect_hook(d, "mfi", noise = const_noise)
  expect_equal(hk$n_levels, 8L)
  expect_equal(hk$n_affected, 1L)                    # only level 2 left above the peak
  out <- hook_mask(d, hk)
  expect_equal(unique(out$exclusion_reason[out$dilution == lv[1]]), "masked")
  expect_equal(unique(out$exclusion_reason[out$dilution == lv[2]]), "prozone")
  expect_equal(unique(out$exclusion_reason[out$dilution == lv[8]]), "masked")
  expect_false(any(out$included[out$dilution %in% lv[c(1, 2, 8)]]))
})

test_that("cap and minimum-levels guards stop the rule and flag it", {
  d <- sim_curve(depth = 3, seed = 11)
  hk <- detect_hook(d, "mfi", noise = const_noise)
  capped <- attr(hook_mask(d, hk, hook_mask_max_levels = 2), "hook_summary")
  expect_equal(capped$n_masked, 2L)
  expect_equal(capped$guard, "cap")
  expect_true(capped$unresolved)
  # 8 levels, depth 3, 5-parameter model: keep >= 6, so only 2 may go.
  d8 <- sim_curve(depth = 3, n_levels = 8, seed = 12)
  s8 <- attr(hook_mask(d8, detect_hook(d8, "mfi", noise = const_noise)), "hook_summary")
  expect_equal(s8$n_masked, 2L)
  expect_equal(s8$guard, "min_levels")
  expect_true(s8$unresolved)
  # A 4-parameter model allows the full depth (keep >= 5).
  s8b <- attr(hook_mask(d8, detect_hook(d8, "mfi", noise = const_noise), n_params = 4),
              "hook_summary")
  expect_equal(s8b$n_masked, 3L)
  expect_false(s8b$unresolved)
})

test_that("curves in one group are examined separately", {
  d <- rbind(sim_curve(depth = 0, curve_id = 1, seed = 13),
             sim_curve(depth = 2, curve_id = 2, seed = 14))
  out <- apply_hook_mask(d, "mfi", noise = const_noise)
  s <- attr(out, "hook_summary")
  expect_equal(s$n_masked, c(0L, 2L))
  expect_true(all(out$included[out$curve_id == 1]))
  expect_equal(sum(!out$included[out$curve_id == 2]), 4L)
})

pp <- function(d, ...) preprocess_standards(
  d, antigen_settings = list(standard_curve_concentration = 100),
  response_variable = "mfi", independent_variable = "concentration",
  is_log_response = TRUE, ...)

test_that("preprocess_standards: 'mask' masks before the other steps", {
  d <- sim_curve(depth = 2, seed = 15)
  r <- pp(d, hook_handling = "mask", hook_noise = const_noise)
  top2 <- sort(unique(d$dilution))[1:2]
  expect_true(all(!r$data$included[r$data$dilution %in% top2]))
  expect_true(all(r$data$exclusion_reason[r$data$dilution %in% top2] == "prozone"))
  expect_equal(r$antigen_fit_options$hook_handling, "mask")
  expect_false(r$antigen_fit_options$apply_prozone)
  expect_equal(r$derived_stats$n_hook_masked_levels, 2L)
  expect_true(is.na(r$derived_stats$prozone_peak_response))  # no reflection
  expect_equal(r$hook$n_masked, 2L)
  # Masked rows are untouched (no reflection), so they keep the raw response.
  m <- r$data$dilution %in% top2
  expect_equal(r$data$mfi[m], log10(d$mfi[m]))
})

test_that("preprocess_standards: legacy flag reproduces the old outputs", {
  d <- sim_curve(depth = 2, seed = 16)
  old_t <- pp(d, apply_prozone = TRUE)
  new_t <- pp(d, hook_handling = "correct", apply_prozone = FALSE)
  expect_equal(new_t$data, old_t$data)
  expect_equal(old_t$antigen_fit_options$hook_handling, "correct")
  expect_true(old_t$antigen_fit_options$apply_prozone)
  old_f <- pp(d, apply_prozone = FALSE)
  new_f <- pp(d, hook_handling = "none")
  expect_equal(new_f$data, old_f$data)
  expect_null(old_f$hook)
  expect_true(all(old_f$data$included))
  expect_false("exclusion_reason" %in% names(old_f$data))
})

test_that("new_study_params carries the hook settings", {
  sp <- new_study_params()
  expect_equal(sp$hook_handling, "correct")
  expect_true(sp$apply_prozone)
  sp <- new_study_params(hook_handling = "mask", hook_mask_sd = 1.5,
                         hook_mask_max_levels = 2)
  expect_equal(sp$hook_handling, "mask")
  expect_false(sp$apply_prozone)
  expect_identical(sp$hook_mask_max_levels, 2L)
  expect_error(new_study_params(hook_mask_sd = 0))
  expect_error(new_study_params(hook_mask_max_levels = 1.5))
  expect_error(new_study_params(hook_handling = "reflect"))
})
