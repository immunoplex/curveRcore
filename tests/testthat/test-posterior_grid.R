# Prior-based posterior summaries (curveRcore 0.14.0).

sim_group <- function(n = 150, nm = 1, seed = 11, np = 2) {
  set.seed(seed)
  p <- list(a = 1.0, b = 1.2, c = 1.5, d = 4.0)
  S <- 120
  draws <- list(a = rnorm(S, p$a, .01), b = rnorm(S, p$b, .01), c = rnorm(S, p$c, .01), d = rnorm(S, p$d, .01))
  pop <- list(sigma_obs = rep(0.08, S), nu = rep(8, S))
  lq <- 1.0
  plates <- lapply(seq_len(np), function(j) {
    zero <- runif(n) < 0.1
    xt <- ifelse(zero, -Inf, rnorm(n, lq + 0.3, 0.6))
    mu <- ifelse(zero, p$a, logistic4(xt, p$a, p$b, p$c, p$d))
    y <- mu + nm * 0.08 * stats::rt(n, 8)
    list(y = y, dilution = rep(1, n), draws = draws, truth = ifelse(zero, 0, 10^xt))
  })
  list(plates = plates, pop = pop, grid = posterior_grid(lq, 3.5), lq = lq)
}

test_that("grid has a zero point and a log10 grid", {
  g <- posterior_grid(1, 3, n = 50)
  expect_equal(length(g$x), 51L); expect_equal(g$x[1], 0)
  expect_true(g$below[1]); expect_equal(sum(g$below), 1L + sum(g$g < 1))
})

test_that("intervals cover the truth near the nominal rate and stamps are written", {
  s <- sim_group()
  r <- posterior_group(s$plates, s$pop, "logistic4", s$grid, n_draws = 60)
  expect_equal(r$samples[[1]]$prior_source[1], "fitted")
  expect_equal(r$samples[[1]]$prior_zero_prob[1], 0.05)
  expect_true(r$samples[[1]]$noise_factor[1] >= 1 && r$samples[[1]]$noise_factor[1] <= POSTERIOR_NOISE_MAX)
  tr <- unlist(lapply(s$plates, `[[`, "truth")); d <- do.call(rbind, r$samples)
  cov <- mean(tr >= pmax(d$post_q_lo - 0.01 * 10^s$lq, 0) & tr <= d$post_q_hi, na.rm = TRUE)
  expect_gt(cov, 0.90)
  expect_true(all(d$post_p_below_lloq >= 0 & d$post_p_below_lloq <= 1, na.rm = TRUE))
  expect_true(all(d$post_mean_below_lloq <= 10^s$lq * 1.0001, na.rm = TRUE))
})

test_that("noise factor rises when samples are noisier than the standards", {
  k1 <- posterior_group(sim_group(nm = 1)$plates, sim_group(nm = 1)$pop, "logistic4", sim_group()$grid, n_draws = 40)$prior$noise_factor
  s3 <- sim_group(nm = 3)
  k3 <- posterior_group(s3$plates, s3$pop, "logistic4", s3$grid, n_draws = 40)$prior$noise_factor
  expect_lt(k1, 1.5); expect_gt(k3, 2)
})

test_that("dilution scales the reported concentrations and shifts the prior", {
  s <- sim_group(n = 60, np = 1)
  a <- posterior_group(s$plates, s$pop, "logistic4", s$grid, n_draws = 30, prior = list(location = 1.3, sd = 0.6))
  p2 <- s$plates; p2[[1]]$dilution <- rep(10, 60)
  b <- posterior_group(p2, s$pop, "logistic4", s$grid, n_draws = 30, prior = list(location = 2.3, sd = 0.6))
  expect_equal(b$samples[[1]]$post_q_med, 10 * a$samples[[1]]$post_q_med, tolerance = 1e-8)
  expect_equal(a$samples[[1]]$prior_source[1], "stored")
})

test_that("too few samples, no stored prior and default_prior = FALSE gives no prior-based columns", {
  s <- sim_group(n = 5, np = 1)
  r <- posterior_group(s$plates, s$pop, "logistic4", s$grid, n_draws = 20, min_samples = 20, default_prior = FALSE)
  expect_equal(r$samples[[1]]$prior_source[1], "none"); expect_true(all(is.na(r$samples[[1]]$post_mean)))
  expect_null(r$prior)
})

test_that("too few samples and no stored prior uses the default prior and says so", {
  s <- sim_group(n = 8, np = 1)
  r <- posterior_group(s$plates, s$pop, "logistic4", s$grid, n_draws = 30, min_samples = 20)
  d <- r$samples[[1]]
  expect_equal(d$prior_source[1], "default")
  expect_equal(d$prior_location[1], s$lq + POSTERIOR_DEFAULT_OFFSET)
  expect_equal(d$prior_sd[1], POSTERIOR_DEFAULT_SD); expect_equal(d$prior_zero_prob[1], 0.05)
  expect_equal(d$posterior_rule[1], "post-1.3")
  expect_true(any(d$post_status == "ok"))
  expect_equal(r$prior$location, d$prior_location[1])
  # a stored prior still wins, and enough samples still fit their own prior
  expect_equal(posterior_group(s$plates, s$pop, "logistic4", s$grid, n_draws = 30,
    prior = list(location = 2, sd = 0.5))$samples[[1]]$prior_source[1], "stored")
  big <- sim_group(n = 60, np = 1)
  expect_equal(posterior_group(big$plates, big$pop, "logistic4", big$grid, n_draws = 30)$samples[[1]]$prior_source[1], "fitted")
})

test_that("posterior_default_prior shifts the location with the dilution", {
  a <- posterior_default_prior(1.0); b <- posterior_default_prior(1.0, dilution = c(100, 100, 100))
  expect_equal(a$location, 1.65); expect_equal(b$location, 3.65)
  expect_equal(a$sd, 2.0); expect_equal(a$zero_prob, 0.05)
})

test_that("default-prior intervals cover the truth wherever the group sits (93-99% in the simulation behind the default)", {
  hit <- 0; tot <- 0
  for (rel in c(-1.5, 0, 1.5, 3)) for (rep in 1:6) {
    s <- sim_group(n = 10, np = 1, seed = 100 * rep + round(10 * rel + 20))
    set.seed(rep + 50); p <- s$plates[[1]]
    xt <- ifelse(runif(10) < 0.05, -Inf, rnorm(10, s$lq + rel, 0.65))
    mu <- ifelse(is.infinite(xt), 1.0, logistic4(xt, 1.0, 1.2, 1.5, 4.0)); p$y <- mu + 0.08 * stats::rt(10, 8); p$truth <- ifelse(is.infinite(xt), 0, 10^xt)
    r <- posterior_group(list(p), s$pop, "logistic4", s$grid, n_draws = 30)
    d <- r$samples[[1]]; ok <- d$post_status == "ok"
    hit <- hit + sum(p$truth[ok] >= pmax(d$post_q_lo[ok] - 0.01 * 10^s$lq, 0) & p$truth[ok] <= d$post_q_hi[ok], na.rm = TRUE); tot <- tot + sum(ok)
  }
  expect_gt(hit / tot, 0.90)
})

test_that("a response above what the curve can produce gets no prior-based value", {
  s <- sim_group(n = 40, np = 1)
  s$plates[[1]]$y[1] <- 4.5
  r <- posterior_group(s$plates, s$pop, "logistic4", s$grid, n_draws = 30)
  d <- r$samples[[1]]
  expect_equal(d$post_status[1], "above_standards"); expect_true(is.na(d$post_mean[1]))
  expect_equal(d$post_status[2], "ok")
})

test_that("calib_samples DDL carries the posterior columns", {
  p <- testthat::test_path("..", "..", "inst", "sql", "calib_schema.sql")
  testthat::skip_if(!file.exists(p), "calib_schema.sql not available (installed package)")
  sql <- paste(readLines(p, warn = FALSE), collapse = "\n")
  for (cn in posterior_columns()$column)
    expect_true(grepl(paste0("ADD COLUMN IF NOT EXISTS ", cn, " "), sql, fixed = TRUE), info = cn)
  expect_equal(calib_schema_version(), "0.8.0")
})

test_that("a group whose samples cover the whole range gets a bounded prior, not a runaway one (post-1.3)", {
  s <- sim_group(n = 400, np = 2, seed = 5)
  for (j in seq_along(s$plates)) {              # concentrations spread over the whole grid, a third beyond the ceiling
    set.seed(10 + j); xt <- runif(400, s$lq - 1, 3.4)
    s$plates[[j]]$y <- logistic4(xt, 1.0, 1.2, 1.5, 4.0) + 0.08 * stats::rt(400, 8)
    s$plates[[j]]$y[sample(400, 130)] <- 4.0 + abs(stats::rnorm(130, 0, 0.1))
  }
  r <- posterior_group(s$plates, s$pop, "logistic4", s$grid, n_draws = 30)
  pr <- r$prior
  expect_lte(pr$sd, 3 + 1e-8); expect_gte(pr$sd, 0.1 - 1e-8)
  expect_true(pr$location >= min(s$grid$g) && pr$location <= max(s$grid$g))
  d <- do.call(rbind, r$samples); expect_equal(d$prior_sd[1], pr$sd)
  expect_true(any(d$post_status == "above_standards")); expect_true(any(d$post_status == "ok"))
})

test_that("noise cap is 7; a group with 6x scatter recovers k near 6 (capped), a normal group near 1 (0.14.2)", {
  expect_equal(POSTERIOR_NOISE_MAX, 7)
  expect_equal(formals(posterior_fit_prior)$noise_max, quote(POSTERIOR_NOISE_MAX))
  expect_equal(formals(posterior_group)$noise_max, quote(POSTERIOR_NOISE_MAX))
  s6 <- sim_group(n = 300, nm = 6, seed = 21)
  r6 <- posterior_group(s6$plates, s6$pop, "logistic4", s6$grid, n_draws = 40)
  # uncapped k was 7.02 for 6x scatter, so with cap 7 it may sit at the cap
  expect_gt(r6$prior$noise_factor, 4.5); expect_lte(r6$prior$noise_factor, 7 + 1e-8)
  s1 <- sim_group(n = 300, nm = 1, seed = 22)
  r1 <- posterior_group(s1$plates, s1$pop, "logistic4", s1$grid, n_draws = 40)
  expect_lt(r1$prior$noise_factor, 1.5)
})

test_that("post_p_below_lloq stays within [0, 1] (0.14.2)", {
  s <- sim_group(n = 200, nm = 3, seed = 31)
  d <- do.call(rbind, posterior_group(s$plates, s$pop, "logistic4", s$grid, n_draws = 30)$samples)
  expect_true(all(d$post_p_below_lloq >= 0 & d$post_p_below_lloq <= 1, na.rm = TRUE))
  src <- paste(deparse(body(posterior_summarize)), collapse = " ")
  expect_true(grepl("min(max(sum(w[grid$below]), 0), 1)", src, fixed = TRUE))
})

test_that("a group with 12x scatter sits exactly at the cap (0.14.2)", {
  s12 <- sim_group(n = 300, nm = 12, seed = 21)
  r12 <- posterior_group(s12$plates, s12$pop, "logistic4", s12$grid, n_draws = 40)
  expect_equal(r12$prior$noise_factor, POSTERIOR_NOISE_MAX, tolerance = 1e-8)
})
