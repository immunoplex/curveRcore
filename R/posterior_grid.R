# =============================================================================
# posterior_grid.R -- prior-based posterior summaries for sample concentrations
#
# For each sample the likelihood of its observed response is evaluated on a grid
# of concentrations (a point at exactly zero plus a log10 grid) and combined with
# a prior: a point mass at zero (probability `zero_prob`, fixed by default) and a
# lognormal for the rest, fitted to the fit group's own samples. Draws of the
# curve parameters (from either engine) are averaged inside the likelihood, so
# the uncertainty of the curve is kept.
#
# A group-level noise factor k >= 1 multiplies the sample noise. It is estimated
# jointly with the prior (marginal likelihood, plug-in curve) so that the
# intervals widen when samples are noisier than the standards.
#
# Evidence and design: dev/curve_ends_guides/PLAN_posterior_implementation_2026-12-07.md
# in i-spi-refactor (tests E1-E4, noise check).
# =============================================================================

#' Version of the prior-based posterior rule
#' @export
POSTERIOR_RULE_VERSION <- "post-1.3"

#' Upper cap of the group noise factor
#'
#' The group noise factor `k` (samples versus standards) is searched between 1 and
#' this value. Raised from 4 to 7 in 0.14.2: on project 50, 33 of 110 fit groups
#' sat at the old cap of 4.
#' @export
POSTERIOR_NOISE_MAX <- 7

#' Concentration grid for the posterior calculation
#'
#' @param lloq_log10 Numeric scalar, log10 LLOQ (pre-dilution).
#' @param top_log10 Numeric scalar, log10 of the highest standard concentration.
#' @param n Number of log10 grid points (a point at exactly zero is added).
#' @param floor_below Grid starts this many log10 units below the LLOQ.
#' @param above_top Grid ends this many log10 units above the top standard.
#' @return List: `g` (log10 grid), `x` (concentrations, first element 0),
#'   `below` (logical, `x` below the LLOQ; the zero point counts as below),
#'   `lloq_log10`, `top_log10`.
#' @export
posterior_grid <- function(lloq_log10, top_log10, n = 300L, floor_below = 5,
                           above_top = 1) {
  if (!is.finite(lloq_log10) || !is.finite(top_log10))
    stop("posterior_grid(): lloq_log10 and top_log10 must be finite.")
  g <- seq(lloq_log10 - floor_below, top_log10 + above_top, length.out = as.integer(n))
  x <- c(0, 10^g)
  list(g = g, x = x, below = x < 10^lloq_log10, lloq_log10 = lloq_log10, top_log10 = top_log10)
}

#' Mean response and noise on the grid, for each curve draw
#'
#' @param model_name One of the forward models of the package.
#' @param draws List of numeric vectors `a`, `b`, `c`, `d` (and `g` for the
#'   five-parameter models), one value per draw.
#' @param grid Result of [posterior_grid()].
#' @param noise_model `"constant"` or `"add_prop"`.
#' @param sigma_obs,sigma_add,cv Numeric vectors, one value per draw (the ones
#'   not needed by the noise model may be `NULL`).
#' @param idx Integer vector of the draws to use.
#' @param is_log_response Logical.
#' @return List `mu` and `sigma`, matrices with one row per used draw and one
#'   column per grid point (the first column is the zero concentration).
#' @export
posterior_curve_matrices <- function(model_name, draws, grid, noise_model = "constant",
                                     sigma_obs = NULL, sigma_add = NULL, cv = NULL,
                                     idx = seq_along(draws$a), is_log_response = TRUE) {
  noise_model <- check_noise_model(noise_model)
  fwd <- function(x, s) {
    p <- lapply(draws, function(v) v[s])
    switch(model_name,
      logistic4  = logistic4(x, p$a, p$b, p$c, p$d),
      logistic5  = logistic5(x, p$a, p$b, p$c, p$d, p$g),
      gompertz4  = gompertz4(x, p$a, p$b, p$c, p$d),
      loglogistic4 = loglogistic4(x, p$a, p$b, p$c, p$d),
      loglogistic5 = loglogistic5(x, p$a, p$b, p$c, p$d, p$g),
      stop("posterior_curve_matrices(): unsupported model '", model_name, "'."))
  }
  m <- length(grid$g) + 1L
  mu <- matrix(NA_real_, length(idx), m); sg <- mu
  for (k in seq_along(idx)) {
    s <- idx[k]
    mu[k, ] <- c(fwd(-60, s), fwd(grid$g, s))
    sg[k, ] <- noise_sd(mu[k, ], noise_model, sigma = sigma_obs[s],
                        sigma_add = if (is.null(sigma_add)) NA_real_ else sigma_add[s],
                        cv = if (is.null(cv)) NA_real_ else cv[s],
                        is_log_response = is_log_response)
  }
  list(mu = mu, sigma = sg)
}

#' Likelihood of each sample on the grid, averaged over curve draws
#'
#' Student-t observation error. Rows with a missing response are `NA`.
#'
#' @param y Numeric vector of observed responses (fitting scale), one per sample.
#' @param mu,sigma Matrices from [posterior_curve_matrices()].
#' @param nu Numeric, degrees of freedom: one per draw (rows of `mu`) or a scalar.
#' @param noise_factor Numeric scalar >= 0, multiplies `sigma`.
#' @return Matrix, samples x grid points.
#' @export
posterior_likelihood <- function(y, mu, sigma, nu, noise_factor = 1) {
  n <- length(y); S <- nrow(mu)
  if (length(nu) == 1L) nu <- rep(nu, S)
  L <- matrix(0, n, ncol(mu))
  for (s in seq_len(S)) {
    sg <- rep(noise_factor * sigma[s, ], each = n)
    L <- L + stats::dt(outer(y, mu[s, ], "-") / sg, nu[s]) / sg
  }
  L / S
}

# -- prior ------------------------------------------------------------------

#' Default prior for a group with no stored record and too few samples
#'
#' The prior is wide and sits a fixed distance above the LLOQ: lognormal with
#' location `log10(LLOQ) + log10(dilution) + 0.65` and SD 2.0 (log10), plus the
#' fixed point mass at zero. Chosen from stored results of 25 projects (1,752
#' groups): over held-out projects it had the highest mean per-sample likelihood
#' of the candidates tried, and in simulation (true group location from 2 below
#' to 3.5 above the LLOQ) the 95% intervals covered 97.7% of the true values.
#' It is used only when a group has no stored prior and fewer than
#' `min_samples` samples; a group with enough samples fits its own prior.
#' Evidence: dev/curve_ends_guides/FINDINGS_fallback_prior_2026-12-07.md in
#' i-spi-refactor.
#'
#' @param lloq_log10 Numeric scalar, log10 LLOQ (pre-dilution).
#' @param dilution Numeric vector of the samples' dilution factors (default 1);
#'   the median of `log10(dilution)` shifts the location, because the prior acts
#'   on dilution-corrected concentration.
#' @param offset,sd Location offset above the LLOQ and SD, both log10.
#' @param zero_prob Fixed probability of exactly zero.
#' @return List `location`, `sd`, `zero_prob`.
#' @export
posterior_default_prior <- function(lloq_log10, dilution = 1, offset = POSTERIOR_DEFAULT_OFFSET,
                                    sd = POSTERIOR_DEFAULT_SD, zero_prob = 0.05) {
  ld <- suppressWarnings(log10(dilution)); ld <- ld[is.finite(ld)]
  list(location = lloq_log10 + (if (length(ld)) stats::median(ld) else 0) + offset,
       sd = sd, zero_prob = zero_prob)
}

#' Offset (log10) of the default prior location above the LLOQ
#' @export
POSTERIOR_DEFAULT_OFFSET <- 0.65

#' SD (log10) of the default prior
#' @export
POSTERIOR_DEFAULT_SD <- 2.0


.post_prior_vec <- function(location, sd, zero_prob, g, shift = 0) {
  # the prior is on the dilution-corrected concentration: log10(x * dilution) = g + shift
  pg <- stats::dnorm(g + shift, location, sd)
  s <- sum(pg)
  if (!is.finite(s) || s <= 0) pg <- rep(1 / length(g), length(g)) else pg <- pg / s
  c(zero_prob, (1 - zero_prob) * pg)
}

.post_nll <- function(L0s, zero_prob, location, log_sd, g) {
  log_sd <- max(min(log_sd, 3), -4)
  v <- 0
  for (b in L0s) {                       # blocks of samples with one dilution
    pv <- .post_prior_vec(location, exp(log_sd), zero_prob, g, b$shift)
    mix <- as.vector(b$L %*% pv)
    v <- v - sum(log(pmax(mix, 1e-300)))
  }
  if (is.finite(v)) v else 1e12
}

#' Fit the group prior (and the sample noise factor) to a fit group
#'
#' Uses the plug-in (mean over draws) mean response and noise of each plate; the
#' prior is a point mass at zero with probability `zero_prob` plus a lognormal on
#' the grid. The noise factor `k` is at least 1 and at most `noise_max`.
#'
#' @param plates List with one element per plate: `y` (responses of the samples)
#'   `dilution` (optional, one per sample) and `mu_bar`, `sigma_bar` (grid vectors,
#'   first element zero concentration).
#' @param nu Numeric scalar, degrees of freedom of the error (median over draws).
#' @param grid Result of [posterior_grid()].
#' @param zero_prob Probability of exactly zero, fixed. Default 0.05.
#' @param prior Optional list `location`, `sd` (log10) to hold the prior fixed
#'   (borrowed from a stored record); then only the noise factor is fitted.
#' @param fit_noise Logical; fit the noise factor (otherwise it is 1).
#' @param noise_max Upper limit of the noise factor (default [POSTERIOR_NOISE_MAX], 7).
#' @param sd_max,sd_min Limits of the spread (SD, log10) of the fitted prior. On the
#'   concentration grid (about 8 log10 units wide) a spread of 3 or more is already
#'   flat, so larger values cannot be told apart; on real data without a bound the
#'   fit ran to the optimiser's limit (SD 20) with a location far outside the grid.
#'   The fitted location is also kept inside the range of the grid. A fitted spread
#'   at `sd_max` means that the samples of the group do not support a narrower
#'   assumption.
#' @param maxit Iteration limit of the optimiser.
#' @return List `location`, `sd`, `zero_prob`, `noise_factor`, `n_samples`.
#' @export
posterior_fit_prior <- function(plates, nu, grid, zero_prob = 0.05, prior = NULL,
                                fit_noise = TRUE, noise_max = POSTERIOR_NOISE_MAX, maxit = 150L,
                                sd_max = 3, sd_min = 0.1) {
  g <- grid$g
  n_samples <- sum(vapply(plates, function(p) sum(is.finite(p$y)), 0L))
  L0k <- function(k) unlist(lapply(plates, function(p) {
    ok <- is.finite(p$y); y <- p$y[ok]
    ld <- log10(if (is.null(p$dilution)) rep(1, length(p$y)) else p$dilution)[ok]; ld[!is.finite(ld)] <- 0
    sc <- rep(k * p$sigma_bar, each = length(y))
    L0 <- stats::dt(outer(y, p$mu_bar, "-") / sc, nu) / sc
    lapply(unique(ld), function(sh) list(L = L0[ld == sh, , drop = FALSE], shift = sh))
  }), recursive = FALSE)
  lk_of <- function(t) exp(min(max(t, 0), log(noise_max)))
  lq <- grid$lloq_log10
  if (is.null(prior)) {
    lo <- min(g); hi <- max(g)
    loc_of <- function(t) lo + (hi - lo) * stats::plogis(t)
    sd_of  <- function(t) sd_min + (sd_max - sd_min) * stats::plogis(t)
    f <- function(th) .post_nll(L0k(if (fit_noise) lk_of(th[3]) else 1), zero_prob,
                                loc_of(th[1]), log(sd_of(th[2])), g)
    start <- c(stats::qlogis(min(max((lq + POSTERIOR_DEFAULT_OFFSET - lo) / (hi - lo), 0.05), 0.95)),
               stats::qlogis(min(max((1 - sd_min) / (sd_max - sd_min), 0.05), 0.95)), 0)
    o <- stats::optim(start, f, method = "Nelder-Mead", control = list(maxit = maxit))$par
    list(location = loc_of(o[1]), sd = sd_of(o[2]),
         zero_prob = zero_prob, noise_factor = if (fit_noise) lk_of(o[3]) else 1,
         n_samples = n_samples)
  } else {
    k <- 1
    if (fit_noise) {
      f <- function(t) .post_nll(L0k(lk_of(t)), zero_prob, prior$location, log(prior$sd), g)
      k <- lk_of(stats::optimize(f, c(0, log(noise_max)))$minimum)
    }
    list(location = prior$location, sd = prior$sd, zero_prob = zero_prob,
         noise_factor = k, n_samples = n_samples)
  }
}

#' Posterior summaries for samples on the grid
#'
#' @param L Likelihood matrix (samples x grid) from [posterior_likelihood()].
#' @param prior List `location`, `sd`, `zero_prob`.
#' @param grid Result of [posterior_grid()].
#' @param dilution Numeric vector, one per sample (or scalar).
#' @param probs Length-3 quantile levels.
#' @return Data frame: `post_mean`, `post_mean_below_lloq`, `post_q_lo`,
#'   `post_q_med`, `post_q_hi`, `post_p_below_lloq` (dilution-corrected
#'   concentrations; quantile `NA` and mean `NA` when the posterior runs into the
#'   top of the grid, i.e. no upper bound is supported) and `post_status`
#'   (`ok`, `no_data`, or `above_standards` when the signal lies above the range
#'   of the standards, in which case the other columns are `NA`).
#' @export
posterior_summarize <- function(L, prior, grid, dilution = 1, probs = c(0.025, 0.5, 0.975)) {
  n <- nrow(L); if (length(dilution) == 1L) dilution <- rep(dilution, n)
  ldil <- log10(dilution); ldil[!is.finite(ldil)] <- 0
  W <- L; for (sh in unique(ldil)) { r <- which(ldil == sh)
    W[r, ] <- sweep(L[r, , drop = FALSE], 2, .post_prior_vec(prior$location, prior$sd, prior$zero_prob, grid$g, sh), "*") }
  rs <- rowSums(W)
  ok <- is.finite(rs) & rs > 0
  W[ok, ] <- W[ok, , drop = FALSE] / rs[ok]
  m <- ncol(W); x <- grid$x
  out <- data.frame(post_mean = rep(NA_real_, n), post_mean_below_lloq = NA_real_,
                    post_q_lo = NA_real_, post_q_med = NA_real_, post_q_hi = NA_real_,
                    post_p_below_lloq = NA_real_, post_status = ifelse(ok, "ok", "no_data"),
                    stringsAsFactors = FALSE)
  # A response above what the curve can produce is not a case for a prior: where
  # the likelihood alone puts most of its weight above the top standard, no
  # prior-based value is given (the interval columns of the engine apply).
  above <- rep(FALSE, n); gt <- grid$g > grid$top_log10
  for (i in which(ok)) { lf <- L[i, -1]; if (sum(lf) > 0 && sum(lf[gt]) / sum(lf) > 0.5) above[i] <- TRUE }
  out$post_status[above] <- "above_standards"
  for (i in which(ok & !above)) {
    w <- W[i, ]; cs <- cumsum(w); d <- dilution[i]
    q <- vapply(probs, function(p) { j <- sum(cs < p) + 1L; if (j >= m) NA_real_ else x[j] * d }, 0)
    out$post_q_lo[i] <- q[1]; out$post_q_med[i] <- q[2]; out$post_q_hi[i] <- q[3]
    pb <- min(max(sum(w[grid$below]), 0), 1); out$post_p_below_lloq[i] <- pb
    if (pb > 0) out$post_mean_below_lloq[i] <- sum(w[grid$below] * x[grid$below]) / pb * d
    if (w[m] < 0.01) out$post_mean[i] <- sum(w * x) * d
  }
  out
}

#' Prior-based posterior summaries for one fit group
#'
#' Convenience wrapper over the pieces above, for one fit group of plates that
#' share the population-level noise (as in the Bayesian engine).
#'
#' @param plates List, one per plate: `y`, `dilution`, `draws` (list `a`..`d`,
#'   `g`).
#' @param pop List `sigma_obs`, optional `sigma_add`, `cv`, and `nu` (vectors, one
#'   value per draw).
#' @param model_name,noise_model,is_log_response As in [posterior_curve_matrices()].
#' @param grid Result of [posterior_grid()].
#' @param zero_prob Fixed probability of zero.
#' @param prior Optional stored prior (`location`, `sd`) to borrow (Tier 2).
#' @param min_samples Fewer usable samples than this and no borrowed prior: the
#'   default prior is used (`prior_source = "default"`, see
#'   [posterior_default_prior()]), or, with `default_prior = FALSE`, no prior-based
#'   columns (`prior_source = "none"`).
#' @param default_prior Logical; use [posterior_default_prior()] in that case.
#'   Default TRUE.
#' @param n_draws Number of draws used.
#' @param fit_noise Fit the noise factor.
#' @param noise_max Upper bound of the group noise factor (default [POSTERIOR_NOISE_MAX]).
#' @param seed Integer seed for the draw selection.
#' @return List: `samples` (list of data frames, one per plate, with the
#'   `post_*` columns and the prior stamp `prior_*`, `noise_factor`) and `prior`.
#' @export
posterior_group <- function(plates, pop, model_name, grid, noise_model = "constant",
                            is_log_response = TRUE, zero_prob = 0.05, prior = NULL,
                            min_samples = 20L, n_draws = 300L, fit_noise = TRUE,
                            noise_max = POSTERIOR_NOISE_MAX, seed = 1L, default_prior = TRUE) {
  nd <- length(pop$sigma_obs); old <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
  set.seed(seed); idx <- sort(sample.int(nd, min(n_draws, nd)))
  if (!is.null(old)) assign(".Random.seed", old, envir = globalenv())
  nu_s <- pop$nu[idx]; nu_h <- stats::median(pop$nu)
  mats <- lapply(plates, function(p) posterior_curve_matrices(model_name, p$draws, grid, noise_model,
           pop$sigma_obs, pop$sigma_add, pop$cv, idx, is_log_response))
  n_use <- sum(vapply(plates, function(p) sum(is.finite(p$y)), 0L))
  stamp <- function(src, pr, k) data.frame(prior_source = src, prior_location = pr$location %||% NA_real_,
           prior_sd = pr$sd %||% NA_real_, prior_zero_prob = pr$zero_prob %||% NA_real_,
           noise_factor = k, posterior_rule = POSTERIOR_RULE_VERSION, stringsAsFactors = FALSE)
  src <- if (is.null(prior)) "fitted" else "stored"
  if (is.null(prior) && n_use < min_samples && isTRUE(default_prior)) {
    prior <- posterior_default_prior(grid$lloq_log10, unlist(lapply(plates, function(p) p$dilution)), zero_prob = zero_prob)
    src <- "default"
  }
  if (is.null(prior) && n_use < min_samples) {
    res <- lapply(plates, function(p) cbind(posterior_summarize(matrix(NA_real_, length(p$y), length(grid$g) + 1L),
      list(location = 0, sd = 1, zero_prob = zero_prob), grid), stamp("none", list(), NA_real_)))
    return(list(samples = res, prior = NULL))
  }
  pl <- lapply(seq_along(plates), function(j) list(y = plates[[j]]$y, dilution = plates[[j]]$dilution, mu_bar = colMeans(mats[[j]]$mu),
                                                    sigma_bar = colMeans(mats[[j]]$sigma)))
  fit <- posterior_fit_prior(pl, nu_h, grid, zero_prob, prior, fit_noise, noise_max)
  res <- lapply(seq_along(plates), function(j) {
    p <- plates[[j]]; ok <- is.finite(p$y); L <- matrix(NA_real_, length(p$y), length(grid$g) + 1L)
    if (any(ok)) L[ok, ] <- posterior_likelihood(p$y[ok], mats[[j]]$mu, mats[[j]]$sigma, nu_s, fit$noise_factor)
    cbind(posterior_summarize(L, fit, grid, p$dilution), stamp(src, fit, fit$noise_factor))
  })
  list(samples = res, prior = fit)
}

#' Columns added to `calib_samples` by the posterior calculation
#'
#' @return Data frame `column`, `type`, `description`, in DDL order.
#' @export
posterior_columns <- function() {
  do.call(rbind, list(
    data.frame(column = "post_mean", type = "double precision", description = "Posterior mean concentration under the stated prior (natural scale x dilution). NULL when no prior-based value is given.", stringsAsFactors = FALSE),
    data.frame(column = "post_mean_below_lloq", type = "double precision", description = "Posterior mean over the part of the posterior below the LLOQ (natural scale x dilution).", stringsAsFactors = FALSE),
    data.frame(column = "post_q_lo", type = "double precision", description = "Lower 2.5% point of the posterior (natural scale x dilution; 0 when the lower point is exactly zero).", stringsAsFactors = FALSE),
    data.frame(column = "post_q_med", type = "double precision", description = "Posterior median (natural scale x dilution).", stringsAsFactors = FALSE),
    data.frame(column = "post_q_hi", type = "double precision", description = "Upper 97.5% point of the posterior (natural scale x dilution); NULL when the posterior runs into the top of the grid.", stringsAsFactors = FALSE),
    data.frame(column = "post_p_below_lloq", type = "double precision", description = "Posterior probability that the concentration lies below the LLOQ (pre-dilution scale).", stringsAsFactors = FALSE),
    data.frame(column = "post_status", type = "text", description = "ok, no_data or above_standards (signal above the range of the standards: no prior-based value).", stringsAsFactors = FALSE),
    data.frame(column = "prior_source", type = "text", description = "fitted (on this fit group), stored (borrowed from a stored record), default (the wide default prior, for a group with no record and too few samples) or none.", stringsAsFactors = FALSE),
    data.frame(column = "prior_location", type = "double precision", description = "Mean of log10 dilution-corrected concentration in the lognormal part of the prior.", stringsAsFactors = FALSE),
    data.frame(column = "prior_sd", type = "double precision", description = "Standard deviation (log10) of the lognormal part of the prior.", stringsAsFactors = FALSE),
    data.frame(column = "prior_zero_prob", type = "double precision", description = "Probability of exactly zero assumed in the prior.", stringsAsFactors = FALSE),
    data.frame(column = "noise_factor", type = "double precision", description = "Group factor (at least 1 and capped at POSTERIOR_NOISE_MAX = 7; a group at the cap is flagged, not widened without limit) by which the sample noise was multiplied, estimated from the group's samples.", stringsAsFactors = FALSE)
  ))
}
