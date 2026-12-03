# Low-end spike / dip detection on simulated fit groups with a known truth.

sim_group <- function(n_plates = 12, n_levels = 10, sd = 0.02, seed = 1,
                      spikes = NULL, plate_sd = 0.05, mid = 2) {
  set.seed(seed)
  dil <- 5 * 4^(0:(n_levels - 1))
  x <- log10(1 / dil)
  mu <- 1.5 + 2.5 / (1 + exp(-3 * (x - min(x) - mid)))
  d <- do.call(rbind, lapply(seq_len(n_plates), function(p) {
    data.frame(curve_id = p, dilution = dil,
               mfi = 10^(mu + stats::rnorm(1, 0, plate_sd) + stats::rnorm(n_levels, 0, sd)),
               included = TRUE)
  }))
  for (s in spikes) {   # list(curve, rank_from_dilute_end, log10_shift)
    r <- which(d$curve_id == s[[1]])
    r <- r[order(d$dilution[r], decreasing = TRUE)][s[[2]]]
    d$mfi[r] <- d$mfi[r] * 10^s[[3]]
  }
  d
}

test_that("resolve_low_end_handling defaults to flag and validates", {
  expect_equal(resolve_low_end_handling(NULL), "flag")
  expect_equal(resolve_low_end_handling(NA), "flag")
  expect_equal(resolve_low_end_handling(" MASK "), "mask")
  expect_error(resolve_low_end_handling("drop"), "low_end_handling")
})

test_that("cross-plate rule finds a spike and a dip, and nothing in clean data", {
  clean <- sim_group()
  f0 <- detect_low_end(clean, "mfi")
  expect_equal(nrow(f0), 0L)
  expect_equal(attr(f0, "group")$method, "cross_plate")
  expect_true(all(attr(f0, "assessment")$assessed))

  d <- sim_group(spikes = list(list(3, 1, 0.5), list(7, 2, -0.5)))
  f <- detect_low_end(d, "mfi")
  expect_equal(nrow(f), 2L)
  expect_equal(f$side[f$curve_id == "3"], "high")
  expect_equal(f$side[f$curve_id == "7"], "low")
  expect_equal(f$rank_dilute[f$curve_id == "3"], 1L)
  expect_equal(f$rank_dilute[f$curve_id == "7"], 2L)
  expect_equal(unique(f$method), "cross_plate")
})

test_that("sides restrict detection", {
  d <- sim_group(spikes = list(list(3, 1, 0.5), list(7, 2, -0.5)))
  expect_equal(detect_low_end(d, "mfi", low_end_sides = "high")$side, "high")
  expect_equal(detect_low_end(d, "mfi", low_end_sides = "low")$side, "low")
})

test_that("a plate-wide offset is not flagged", {
  d <- sim_group()
  d$mfi[d$curve_id == 4] <- d$mfi[d$curve_id == 4] * 10^0.3
  expect_equal(nrow(detect_low_end(d, "mfi")), 0L)
})

test_that("the sigma floor protects groups with identical values", {
  d <- sim_group(sd = 0, plate_sd = 0)
  d$mfi[d$curve_id == 2 & d$dilution == max(d$dilution)] <-
    d$mfi[d$curve_id == 2 & d$dilution == max(d$dilution)] * 10^0.05
  expect_equal(nrow(detect_low_end(d, "mfi")), 0L)      # 0.05 < 4 * 0.03
  d$mfi[d$curve_id == 2 & d$dilution == max(d$dilution)] <-
    d$mfi[d$curve_id == 2 & d$dilution == max(d$dilution)] * 10^0.2
  expect_equal(nrow(detect_low_end(d, "mfi")), 1L)
})

test_that("only the most dilute levels are examined", {
  d <- sim_group(spikes = list(list(3, 5, 0.6)))
  expect_equal(nrow(detect_low_end(d, "mfi")), 0L)
})

test_that("max per curve keeps the largest deviations", {
  d <- sim_group(spikes = list(list(3, 1, 0.5), list(3, 2, -0.9)))
  expect_equal(nrow(detect_low_end(d, "mfi", low_end_max_per_curve = 0)), 2L)
  f <- detect_low_end(d, "mfi", low_end_max_per_curve = 1)
  expect_equal(f$rank_dilute, 2L)
})

test_that("excluded wells are ignored in the reference and never flagged", {
  d <- sim_group(spikes = list(list(3, 1, 0.5)))
  r <- which(d$curve_id == 3)[order(d$dilution[d$curve_id == 3], decreasing = TRUE)][1]
  d$included[r] <- FALSE
  expect_equal(nrow(detect_low_end(d, "mfi")), 0L)
})

test_that("small groups use the conservative within-curve fallback", {
  d <- sim_group(n_plates = 4, mid = 3.5, spikes = list(list(2, 1, 0.8)))
  f <- detect_low_end(d, "mfi")
  expect_equal(attr(f, "group")$method, "within_curve")
  expect_equal(nrow(f), 1L)
  expect_equal(f$method, "within_curve")
  expect_equal(f$side, "high")
  # 4.5 SD (floor) passes the cross-plate threshold (4) but not the fallback (5)
  d2 <- sim_group(n_plates = 4, mid = 5, sd = 0, plate_sd = 0, spikes = list(list(2, 1, 0.135)))
  expect_equal(nrow(detect_low_end(d2, "mfi")), 0L)
})

test_that("low_end_mask excludes with reason low_spike and respects the guard", {
  d <- sim_group(spikes = list(list(3, 1, 0.5), list(7, 2, -0.5)))
  out <- apply_low_end(d, "mfi", low_end_handling = "mask")
  expect_equal(sum(!out$included), 2L)
  expect_equal(unique(out$exclusion_reason[!out$included]), "low_spike")
  s <- attr(out, "low_end_summary")
  expect_true(all(s$masked)); expect_equal(attr(s, "rule_version"), LOW_END_RULE_VERSION)

  # guard: 5 levels, five-parameter model needs 6 -> nothing may be masked
  d5 <- sim_group(n_levels = 5, spikes = list(list(3, 1, 0.5)))
  o5 <- apply_low_end(d5, "mfi", low_end_handling = "mask", low_end_levels = 3)
  expect_equal(sum(!o5$included), 0L)
  expect_equal(attr(o5, "low_end_summary")$guard, "min_levels")
})

test_that("flag mode changes nothing; none mode returns the data", {
  d <- sim_group(spikes = list(list(3, 1, 0.5)))
  o <- apply_low_end(d, "mfi", low_end_handling = "flag")
  expect_true(all(o$included)); expect_equal(nrow(attr(o, "low_end_summary")), 1L)
  expect_false(any(attr(o, "low_end_summary")$masked))
  expect_identical(apply_low_end(d, "mfi", low_end_handling = "none"), d)
})

test_that("replicate wells at a flagged level are all flagged", {
  d <- sim_group(spikes = list(list(3, 1, 0.5)))
  dup <- d[d$curve_id == 3 & d$dilution == max(d$dilution), ]
  d <- rbind(d, dup)
  f <- detect_low_end(d, "mfi")
  expect_equal(nrow(f), 2L)
})

test_that("preprocess_standards flags or masks on the model-space response", {
  d <- sim_group(spikes = list(list(3, 1, 0.5)))
  pp <- function(h) preprocess_standards(d, list(standard_curve_concentration = 1e5), "mfi",
                                         "concentration", is_log_response = TRUE,
                                         apply_prozone = FALSE, low_end_handling = h)
  p0 <- pp("none");  expect_null(p0$low_end); expect_true(all(p0$data$included))
  p1 <- pp("flag");  expect_equal(nrow(p1$low_end), 1L); expect_true(all(p1$data$included))
  expect_true(all(p1$low_end_assessment$assessed))
  p2 <- pp("mask")
  expect_equal(sum(!p2$data$included), 1L)
  expect_equal(p2$data$exclusion_reason[!p2$data$included], "low_spike")
  expect_true(isTRUE(p2$low_end$masked))
  # response not on the log scale: skipped
  p3 <- preprocess_standards(d, list(standard_curve_concentration = 1e5), "mfi", "concentration",
                             is_log_response = FALSE, apply_prozone = FALSE, low_end_handling = "mask")
  expect_null(p3$low_end)
})

test_that("no flags: every mode returns a zero-row summary without error", {
  d <- sim_group()
  for (h in c("flag", "mask")) {
    o <- apply_low_end(d, "mfi", low_end_handling = h)
    s <- attr(o, "low_end_summary")
    expect_equal(nrow(s), 0L); expect_true(all(c("masked", "guard") %in% names(s)))
    expect_true(all(o$included))
  }
})
