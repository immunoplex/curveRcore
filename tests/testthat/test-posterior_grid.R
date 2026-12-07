# Prior-based posterior summaries (curveRcore 0.13.0).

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
  expect_true(r$samples[[1]]$noise_factor[1] >= 1 && r$samples[[1]]$noise_factor[1] <= 4)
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

test_that("too few samples and no stored prior gives no prior-based columns", {
  s <- sim_group(n = 5, np = 1)
  r <- posterior_group(s$plates, s$pop, "logistic4", s$grid, n_draws = 20, min_samples = 20)
  expect_equal(r$samples[[1]]$prior_source[1], "none"); expect_true(all(is.na(r$samples[[1]]$post_mean)))
  expect_null(r$prior)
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
  p <- testthat::test_path("..", "..", "R", "calib_schema.sql")
  testthat::skip_if(!file.exists(p), "calib_schema.sql not available (installed package)")
  sql <- paste(readLines(p, warn = FALSE), collapse = "\n")
  for (cn in posterior_columns()$column)
    expect_true(grepl(paste0("ADD COLUMN IF NOT EXISTS ", cn, " "), sql, fixed = TRUE), info = cn)
  expect_equal(calib_schema_version(), "0.8.0")
})
