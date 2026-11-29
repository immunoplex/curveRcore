# ---- Hook (prozone) detection and masking ----
#
# The rule measured in the upper-asymptote study (i-spi-refactor
# dev/RESULTS_upper_asymptote_freq_2026-11-28.md, findings 9-12):
#   1. level means per curve, most concentrated first; the peak is the highest;
#   2. noise SD at the peak response (group noise model, or pooled replicate SD);
#   3. a level more concentrated than the peak that falls more than
#      `hook_mask_sd` noise SDs below the peak is "affected";
#   4. mask every level from the top down through the least concentrated
#      affected level (the measured amount), subject to an optional cap and the
#      guards below.

#' Hook (Prozone) Handling Modes
#'
#' `"none"` (no correction, no masking), `"correct"` (the reflection of
#' [correct_prozone()]; kept so stored results reproduce) and `"mask"` (detect
#' the hook and mask the affected standard levels; see [detect_hook()] and
#' [hook_mask()]).
#' @export
HOOK_HANDLING <- c("none", "correct", "mask")

#' Version of the Hook Masking Rule
#'
#' Recorded with every masking summary so stored results name the rule that
#' produced them.
#' @export
HOOK_RULE_VERSION <- "1"


#' Resolve the Hook Handling Mode
#'
#' `hook_handling` wins when it is set. When it is missing (NULL, NA or empty)
#' the legacy logical `apply_prozone` decides: TRUE -> `"correct"`,
#' FALSE -> `"none"`. Existing studies, which only carry `apply_prozone`,
#' therefore reproduce unchanged.
#'
#' @param hook_handling Character scalar, one of [HOOK_HANDLING], or NULL/NA.
#' @param apply_prozone Logical. Legacy setting, used only when
#'   `hook_handling` is missing.
#' @return One of [HOOK_HANDLING].
#' @export
resolve_hook_handling <- function(hook_handling = NULL, apply_prozone = TRUE) {
  missing_hh <- is.null(hook_handling) || length(hook_handling) == 0L ||
    is.na(hook_handling[1]) || !nzchar(trimws(as.character(hook_handling[1])))
  if (missing_hh) return(if (isTRUE(as.logical(apply_prozone))) "correct" else "none")
  h <- tolower(trimws(as.character(hook_handling[1])))
  if (!(h %in% HOOK_HANDLING))
    stop("hook_handling must be one of: ", paste(HOOK_HANDLING, collapse = ", "),
         " (got '", hook_handling[1], "')", call. = FALSE)
  h
}


# Response on the detection scale: raw response plus the group offset, log10
# when the response is fitted on the log scale (floored at 1e-6 so a value
# <= 0 cannot produce -Inf).
.hook_scale <- function(y, is_log_response, offset = 0) {
  y <- y + offset
  if (isTRUE(is_log_response)) log10(pmax(y, 1e-6)) else y
}

# Curve identifier per row ('.all' when the frame has no curve column).
.hook_curve <- function(data, curve_col) {
  if (!is.null(curve_col) && curve_col %in% names(data)) as.character(data[[curve_col]])
  else rep(".all", nrow(data))
}

# Per-curve level structure from the included, finite rows.
.hook_levels <- function(y, dil) {
  ok <- is.finite(y) & is.finite(dil)
  if (!any(ok)) return(NULL)
  y <- y[ok]; dil <- dil[ok]
  u <- sort(unique(dil))                                  # most concentrated first
  idx <- match(dil, u)
  m <- vapply(seq_along(u), function(i) mean(y[idx == i]), numeric(1))
  list(dil = u, m = m, pk = which.max(m), y = y, idx = idx)
}


#' Rows at or Below Each Curve's Peak
#'
#' Returns the included rows of each curve whose level is at or below the
#' curve's peak (the peak level and every less concentrated level). The
#' hook-free part of the curve is what the group noise for [detect_hook()]
#' should be estimated from, so a hook cannot inflate the noise that is used to
#' detect it.
#'
#' @inheritParams detect_hook
#' @return `data` restricted to those rows.
#' @export
hook_noise_rows <- function(data, response_variable, is_log_response = TRUE,
                            curve_col = "curve_id", dilution_col = "dilution",
                            include_col = "included", offset = 0) {
  inc <- .included_mask(data, include_col)
  cv  <- .hook_curve(data, curve_col)
  y   <- .hook_scale(data[[response_variable]], is_log_response, offset)
  dil <- as.numeric(data[[dilution_col]])
  keep <- rep(FALSE, nrow(data))
  for (cid in unique(cv)) {
    r <- which(cv == cid & inc)
    lv <- .hook_levels(y[r], dil[r])
    if (is.null(lv)) next
    keep[r] <- is.finite(dil[r]) & dil[r] >= lv$dil[lv$pk]
  }
  data[keep, , drop = FALSE]
}


#' Detect the Hook (Prozone) on Each Standard Curve
#'
#' Applies steps 1-3 of the hook rule to every curve in `data` (one fit group:
#' several plates or curves may be passed together; they share the noise).
#'
#' **Levels.** Only included rows with a finite response and dilution count
#' (manual masks are honoured). Level means are taken per distinct dilution,
#' ordered from most concentrated (smallest dilution factor) to least. The peak
#' is the level with the highest mean.
#'
#' **Noise at the peak.** With `noise` supplied (the group noise model, best
#' estimated from [hook_noise_rows()] so the hook cannot inflate it), the SD is
#' [noise_sd()] evaluated at the peak mean (`sd_source = "model"`). Without it,
#' the pooled within-level replicate SD is used (`sd_source = "replicate"`),
#' pooled over the whole group from the peak level and the
#' `replicate_levels - 1` levels just below each curve's peak. The window is
#' kept near the peak on purpose: on a log10 response the low-signal levels are
#' far noisier, and pooling them makes the SD too large to see any hook.
#' The fallback needs replicate wells: with one well per level (as on many
#' multiplex plates) there is no replicate SD, `sd_source = "none"` and nothing
#' is detected, so callers should pass the group noise model. On project data
#' with duplicate wells the fallback agreed with the model-noise detection on
#' 73 of 76 curves (same depth).
#'
#' **Detection.** A level more concentrated than the peak is affected when it
#' falls more than `hook_mask_sd` SDs below the peak. A dip within the noise is
#' not a hook. `n_affected` is the measured amount to mask: every level from the
#' most concentrated through the least concentrated affected level.
#'
#' @param data Data frame of standards (raw response; one fit group).
#' @param response_variable Character. Response column.
#' @param is_log_response Logical. Detect on the log10 scale?
#' @param noise NULL, or a list with `noise_model` (`"constant"` or
#'   `"add_prop"`) and its parameters (`sigma`, or `sigma_add` and `cv`) on the
#'   fitting scale, as taken by [noise_sd()].
#' @param hook_mask_sd Numeric. Detection threshold in noise SDs (default 1).
#' @param curve_col Character. Curve identifier column (absent = one curve).
#' @param dilution_col Character. Dilution factor column; smaller = more
#'   concentrated.
#' @param include_col Character. Logical include column (absent = all rows).
#' @param offset Numeric. Response offset added before log10 (the group's
#'   `response_adjustment$offset`; 0 when every response is positive).
#' @param replicate_levels Integer. Levels pooled per curve for the replicate-SD
#'   fallback, counted from the peak downward (default 3; `Inf` = all levels
#'   at or below the peak).
#'
#' @return A data frame with one row per curve: `curve_id`, `n_levels`,
#'   `peak_rank` (1 = most concentrated level), `peak_dilution`,
#'   `peak_response` (detection scale), `sd_peak`, `sd_source`
#'   (`"model"`, `"replicate"` or `"none"`), `max_drop_sd` (largest drop below
#'   the peak, in SDs), `n_affected`, `hook_detected`, and the list column
#'   `affected_dilutions` (the dilutions of the levels to mask, before guards).
#' @export
detect_hook <- function(data, response_variable, is_log_response = TRUE,
                        noise = NULL, hook_mask_sd = 1,
                        curve_col = "curve_id", dilution_col = "dilution",
                        include_col = "included", offset = 0,
                        replicate_levels = 3L) {
  stopifnot(is.numeric(hook_mask_sd), length(hook_mask_sd) == 1L, hook_mask_sd > 0,
            is.numeric(replicate_levels), length(replicate_levels) == 1L,
            replicate_levels >= 1)
  if (!(dilution_col %in% names(data)))
    stop("detect_hook(): dilution column '", dilution_col, "' not found", call. = FALSE)

  inc <- .included_mask(data, include_col)
  cv  <- .hook_curve(data, curve_col)
  y   <- .hook_scale(data[[response_variable]], is_log_response, offset)
  dil <- as.numeric(data[[dilution_col]])

  ids <- unique(cv)
  lvls <- lapply(ids, function(cid) { r <- which(cv == cid & inc); .hook_levels(y[r], dil[r]) })

  # Fallback noise: pooled replicate SD over the peak and the levels just below.
  rep_sd <- NA_real_
  if (is.null(noise)) {
    ss <- 0; df <- 0
    for (lv in lvls) {
      if (is.null(lv)) next
      for (i in seq(lv$pk, min(length(lv$dil), lv$pk + replicate_levels - 1))) {
        yi <- lv$y[lv$idx == i]
        if (length(yi) > 1L) { ss <- ss + sum((yi - mean(yi))^2); df <- df + length(yi) - 1L }
      }
    }
    if (df > 0) rep_sd <- sqrt(ss / df)
  }

  rows <- lapply(seq_along(ids), function(j) {
    lv <- lvls[[j]]
    if (is.null(lv))
      return(data.frame(curve_id = ids[j], n_levels = 0L, peak_rank = NA_integer_,
                        peak_dilution = NA_real_, peak_response = NA_real_,
                        sd_peak = NA_real_, sd_source = "none", max_drop_sd = NA_real_,
                        n_affected = 0L, hook_detected = FALSE,
                        affected_dilutions = I(list(numeric(0))), stringsAsFactors = FALSE))
    pk_m <- lv$m[lv$pk]
    if (!is.null(noise)) {
      sd_pk <- noise_sd(pk_m, noise$noise_model %||% "constant",
                        sigma = noise$sigma %||% NA_real_,
                        sigma_add = noise$sigma_add %||% NA_real_,
                        cv = noise$cv %||% NA_real_, is_log_response = is_log_response)
      src <- "model"
    } else { sd_pk <- rep_sd; src <- "replicate" }
    if (!(is.finite(sd_pk) && sd_pk > 0)) { sd_pk <- NA_real_; src <- "none" }

    past <- seq_len(lv$pk - 1L)                     # levels more concentrated than the peak
    drop <- pk_m - lv$m[past]
    aff  <- if (is.finite(sd_pk)) past[drop > hook_mask_sd * sd_pk] else integer(0)
    n_aff <- if (length(aff)) max(aff) else 0L
    data.frame(curve_id = ids[j], n_levels = length(lv$dil), peak_rank = lv$pk,
               peak_dilution = lv$dil[lv$pk], peak_response = pk_m,
               sd_peak = sd_pk, sd_source = src,
               max_drop_sd = if (length(past) && is.finite(sd_pk)) max(drop) / sd_pk else 0,
               n_affected = as.integer(n_aff), hook_detected = n_aff > 0,
               affected_dilutions = I(list(lv$dil[seq_len(n_aff)])),
               stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, rows)
  attr(out, "hook_mask_sd") <- hook_mask_sd
  out
}


#' Mask the Hook Levels Found by detect_hook()
#'
#' Step 4 of the hook rule plus its guards. For each curve with a detected
#' hook, the `n_affected` most concentrated levels are masked
#' (`include_col = FALSE`, `reason_col = "prozone"`), unless a cap or a guard
#' stops it:
#'
#' * **cap**: `hook_mask_max_levels > 0` limits the levels masked per curve
#'   (0 = no cap, the measured amount).
#' * **min_levels**: at least `max(min_levels, n_params + 1)` included levels
#'   stay on the curve.
#' * **min_below_peak**: at least 2 levels at or below the peak must exist;
#'   otherwise nothing is masked.
#'
#' The peak level is never masked (only levels more concentrated than it can be
#' affected). Rows already excluded (manual masks) keep their status and reason,
#' and, when `response_variable` is given, wells with no finite response are
#' left alone (they carry none of the curve's data).
#' When a cap or guard stops the rule, the most concentrated levels allowed are
#' masked and the curve is flagged `unresolved` (hook left partly in the fit).
#'
#' @param data Data frame of standards (the same frame passed to [detect_hook()]).
#' @param hooks Output of [detect_hook()].
#' @param hook_mask_max_levels Integer. Most levels masked per curve; 0 = no cap.
#' @param n_params Integer. Parameters of the largest model to be fitted
#'   (default 5).
#' @param min_levels Integer. Minimum included levels kept (default 5).
#' @param response_variable Character or NULL. Response column; when given,
#'   only wells with a finite response are masked.
#' @param reason_col Character. Exclusion-reason column; created when absent
#'   (`"none"` for included rows, `"masked"` for excluded ones).
#' @inheritParams detect_hook
#'
#' @return `data` with masks applied. The per-curve summary is attached as
#'   `attr(., "hook_summary")`: the columns of `hooks` plus `n_masked`,
#'   `guard` (`"none"`, `"cap"`, `"min_levels"`, `"min_below_peak"`),
#'   `unresolved`, and the list column `masked_dilutions`.
#' @export
hook_mask <- function(data, hooks, hook_mask_max_levels = 0L, n_params = 5L,
                      min_levels = 5L, curve_col = "curve_id",
                      dilution_col = "dilution", include_col = "included",
                      reason_col = "exclusion_reason",
                      response_variable = NULL) {
  stopifnot(is.numeric(hook_mask_max_levels), length(hook_mask_max_levels) == 1L,
            hook_mask_max_levels >= 0)
  if (!(include_col %in% names(data))) data[[include_col]] <- TRUE
  inc0 <- .included_mask(data, include_col)
  if (!(reason_col %in% names(data)))
    data[[reason_col]] <- ifelse(inc0, "none", "masked")

  cv  <- .hook_curve(data, curve_col)
  dil <- as.numeric(data[[dilution_col]])
  has_y <- if (is.null(response_variable)) rep(TRUE, nrow(data))
           else is.finite(as.numeric(data[[response_variable]]))
  keep_min <- max(as.integer(min_levels), as.integer(n_params) + 1L)

  hooks$n_masked <- 0L
  hooks$guard <- "none"
  hooks$unresolved <- FALSE
  hooks$masked_dilutions <- I(rep(list(numeric(0)), nrow(hooks)))

  for (j in seq_len(nrow(hooks))) {
    if (!isTRUE(hooks$hook_detected[j])) next
    want <- hooks$n_affected[j]
    n_mask <- want; guard <- "none"
    if (hook_mask_max_levels > 0 && n_mask > hook_mask_max_levels) {
      n_mask <- as.integer(hook_mask_max_levels); guard <- "cap"
    }
    allowed <- max(0L, hooks$n_levels[j] - keep_min)
    if (n_mask > allowed) { n_mask <- allowed; guard <- "min_levels" }
    if (hooks$n_levels[j] - hooks$peak_rank[j] + 1L < 2L) { n_mask <- 0L; guard <- "min_below_peak" }

    md <- hooks$affected_dilutions[[j]][seq_len(n_mask)]
    hit <- cv == hooks$curve_id[j] & inc0 & has_y & dil %in% md
    data[[include_col]][hit] <- FALSE
    data[[reason_col]][hit]  <- "prozone"

    hooks$n_masked[j] <- as.integer(n_mask)
    hooks$guard[j] <- guard
    hooks$unresolved[j] <- n_mask < want
    hooks$masked_dilutions[[j]] <- md
  }
  attr(hooks, "rule_version") <- HOOK_RULE_VERSION
  attr(hooks, "hook_mask_max_levels") <- hook_mask_max_levels
  attr(hooks, "min_levels_kept") <- keep_min
  attr(data, "hook_summary") <- hooks
  data
}


#' Detect and Mask the Hook in One Step
#'
#' Convenience wrapper: [detect_hook()] followed by [hook_mask()]. This is what
#' [preprocess_standards()] calls when `hook_handling = "mask"`.
#'
#' @inheritParams detect_hook
#' @inheritParams hook_mask
#' @return `data` with masks applied and `attr(., "hook_summary")`.
#' @export
apply_hook_mask <- function(data, response_variable, is_log_response = TRUE,
                            noise = NULL, hook_mask_sd = 1,
                            hook_mask_max_levels = 0L, n_params = 5L,
                            min_levels = 5L, curve_col = "curve_id",
                            dilution_col = "dilution", include_col = "included",
                            reason_col = "exclusion_reason", offset = 0,
                            replicate_levels = 3L) {
  hooks <- detect_hook(data, response_variable, is_log_response = is_log_response,
                       noise = noise, hook_mask_sd = hook_mask_sd,
                       curve_col = curve_col, dilution_col = dilution_col,
                       include_col = include_col, offset = offset,
                       replicate_levels = replicate_levels)
  hook_mask(data, hooks, hook_mask_max_levels = hook_mask_max_levels,
            n_params = n_params, min_levels = min_levels, curve_col = curve_col,
            dilution_col = dilution_col, include_col = include_col,
            reason_col = reason_col, response_variable = response_variable)
}
