# Tie rule in select_best_eligible(): among models whose ranking scores are not
# resolved from the best's, choose the simplest. Origin: curveRbayes LOO scores
# within 0.7 elpd of each other, where the winner flipped with the chains.

elig <- function(nms, eligible = TRUE) {
  stats::setNames(lapply(seq_along(nms), function(i) list(
    model_name = nms[i], eligible = rep_len(eligible, length(nms))[i],
    gates = data.frame(), dynamic_range_log10 = 2, lloq = NA, uloq = NA)), nms)
}
nms <- c("logistic5", "logistic4", "loglogistic5", "gompertz4")

test_that("model_n_params counts the canonical forms", {
  expect_identical(unname(model_n_params(c("logistic4", "loglogistic4", "gompertz4",
                                            "logistic5", "loglogistic5", "weibull3", "odd"))),
                   c(4L, 4L, 4L, 5L, 5L, 3L, NA))
})

test_that("without the tie rule nothing changes", {
  sc <- c(logistic5 = 59.23, logistic4 = 59.09, loglogistic5 = 58.62, gompertz4 = 54.38)
  s <- select_best_eligible(elig(nms), sc, "LOO+eligibility", higher_is_better = TRUE)
  expect_identical(s$best_model_name, "logistic5")
  expect_identical(s$best_by_score, "logistic5")
  expect_null(s$tie_table)
  expect_identical(s$criterion, "LOO+eligibility")
})

test_that("LOO virtual tie: the simplest tied model wins (the measured case)", {
  for (sc in list(c(logistic5 = 59.23, logistic4 = 59.09, loglogistic5 = 58.62, gompertz4 = 54.38),
                  c(loglogistic5 = 59.53, logistic4 = 58.93, logistic5 = 58.84, gompertz4 = 54.13))) {
    s <- select_best_eligible(elig(nms), sc, "LOO+eligibility", higher_is_better = TRUE,
                              tie_threshold = 4)
    # both orders of the 5PL winners resolve to the same 4-parameter model
    expect_identical(s$best_model_name, "logistic4")
    expect_identical(s$criterion, "LOO+eligibility+parsimony")
    expect_setequal(s$tied_models, c("logistic5", "logistic4", "loglogistic5"))
    expect_false(s$tie_table$tied[s$tie_table$model_name == "gompertz4"])   # 4.85 behind
  }
})

test_that("a resolved difference keeps the better complex model", {
  sc <- c(logistic5 = 70, logistic4 = 59, loglogistic5 = 58, gompertz4 = 54)
  s <- select_best_eligible(elig(nms), sc, "LOO+eligibility", TRUE, tie_threshold = 4)
  expect_identical(s$best_model_name, "logistic5")
  expect_identical(s$tied_models, "logistic5")
})

test_that("among tied models with equal parameter counts the better score wins", {
  sc <- c(logistic5 = 60, logistic4 = 59, gompertz4 = 58.5, loglogistic5 = 50)
  s <- select_best_eligible(elig(nms), sc, "LOO+eligibility", TRUE, tie_threshold = 4)
  expect_identical(s$best_model_name, "logistic4")
})

test_that("the paired standard error widens a tie beyond the threshold", {
  set.seed(1)
  n <- 40
  base <- rnorm(n, -1, 0.3)
  noise <- rnorm(n, 0, 0.6); noise <- noise - mean(noise)
  pw <- list(logistic5 = base, logistic4 = base - 6 / n + noise)   # exactly 6 elpd behind, noisy
  sc <- vapply(pw, sum, numeric(1))
  se <- sqrt(n) * sd(pw$logistic4 - pw$logistic5)
  expect_gt(se * 2, sc[["logistic5"]] - sc[["logistic4"]])   # unresolved at 2 SE
  a <- elig(names(pw))
  expect_identical(select_best_eligible(a, sc, "LOO", TRUE, tie_threshold = 4)$best_model_name,
                   names(which.max(sc)))
  s <- select_best_eligible(a, sc, "LOO", TRUE, tie_threshold = 4, tie_pointwise = pw)
  expect_identical(s$best_model_name, "logistic4")
  expect_equal(s$tie_table$se_gap[s$tie_table$model_name == "logistic4"], se)
})

test_that("ineligible models are never chosen by the tie rule; AIC direction works", {
  sc <- c(logistic5 = 59.2, logistic4 = 59.1, loglogistic5 = 58.6, gompertz4 = 54.4)
  a <- elig(nms, eligible = c(TRUE, FALSE, TRUE, TRUE))
  s <- select_best_eligible(a, sc, "LOO+eligibility", TRUE, tie_threshold = 4)
  expect_false("logistic4" %in% s$tie_table$model_name)
  expect_identical(s$best_model_name, "logistic5")          # loglogistic5 tied but also 5 params
  aic <- c(logistic5 = -120.0, logistic4 = -119.2, gompertz4 = -110)
  s2 <- select_best_eligible(elig(names(aic)), aic, "AIC+eligibility", FALSE, tie_threshold = 2)
  expect_identical(s2$best_by_score, "logistic5")
  expect_identical(s2$best_model_name, "logistic4")
  # a single eligible model: unchanged, labelled
  s3 <- select_best_eligible(elig("logistic4"), c(logistic4 = 1), "LOO", TRUE, tie_threshold = 4)
  expect_identical(s3$best_model_name, "logistic4")
})
