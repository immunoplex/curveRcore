# ---- Low-end (dilute-end) calibrator spike / dip detection and masking ----
#
# Measured on GAPS projects 17 and 50 (i-spi-refactor
# dev/PLAN_low_end_mask_2026-12-03.md). Residuals of the fitted curve cannot
# find these wells (a 4/5-parameter curve bends to the tail), so the reference
# is the other plates of the same fit group, which share one dilution series:
#   1. for each of the `low_end_levels` most dilute levels (each needs
#      `min_plates_per_level` plates) build the plate x level matrix of the
#      detection-scale response;
#   2. robust two-way (median polish) fit: plate offset + level median;
#   3. sigma = max(1.4826 * MAD of the residuals, `low_end_min_sd`);
#   4. a well is flagged when |residual| > `low_end_sd` * sigma.
# Groups with fewer than `low_end_min_plates` plates use a conservative
# within-curve fallback: the well against the median of the curve's other
# wells among its `fallback_ranks` most dilute levels, threshold
# `low_end_sd + fallback_extra_sd`.

#' Low-End Handling Modes
#'
#' `"none"` (no detection), `"flag"` (detect and record, change nothing; the
#' default) and `"mask"` (exclude the flagged wells from the fit, with
#' `exclusion_reason = "low_spike"`).
#' @export
LOW_END_HANDLING <- c("none", "flag", "mask")

#' Version of the Low-End Rule
#'
#' Recorded with every flag summary so stored results name the rule.
#' @export
LOW_END_RULE_VERSION <- "1"

#' Resolve the Low-End Handling Mode
#'
#' @param low_end_handling Character scalar, one of [LOW_END_HANDLING], or
#'   NULL/NA/empty, which resolves to `"flag"`.
#' @return One of [LOW_END_HANDLING].
#' @export
resolve_low_end_handling <- function(low_end_handling = NULL) {
  if (is.null(low_end_handling) || length(low_end_handling) == 0L ||
      is.na(low_end_handling[1]) || !nzchar(trimws(as.character(low_end_handling[1]))))
    return("flag")
  h <- tolower(trimws(as.character(low_end_handling[1])))
  if (!(h %in% LOW_END_HANDLING))
    stop("low_end_handling must be one of: ", paste(LOW_END_HANDLING, collapse = ", "),
         " (got '", low_end_handling[1], "')", call. = FALSE)
  h
}

# Robust two-way fit: plate (row) offsets + level (column) medians.
.low_polish <- function(m, iter = 12L) {
  mu <- apply(m, 2, stats::median, na.rm = TRUE)
  dl <- rep(0, nrow(m))
  for (i in seq_len(iter)) {
    dl <- apply(sweep(m, 2, mu), 1, stats::median, na.rm = TRUE)
    dl[!is.finite(dl)] <- 0
    mu <- apply(m - dl, 2, stats::median, na.rm = TRUE)
  }
  m - outer(dl, rep(1, ncol(m))) - outer(rep(1, nrow(m)), mu)
}

.low_sides <- function(sides) {
  s <- tolower(as.character(sides))
  if (length(s) == 1L && s == "both") s <- c("high", "low")
  if (!all(s %in% c("high", "low")) || !length(s))
    stop("low_end_sides must be 'both', 'high', 'low' or c('high','low')", call. = FALSE)
  s
}

#' Detect Low-End Spikes and Dips in One Fit Group
#'
#' @param data Data frame of the standards of ONE fit group (all plates that
#'   share a dilution series; raw response).
#' @param response_variable Character. Response column.
#' @param is_log_response Logical. Detect on the log10 scale?
#' @param offset Numeric. Response offset added before log10.
#' @param low_end_sd Numeric. Threshold in robust SDs (default 4).
#' @param low_end_min_sd Numeric. Floor of the SD on the detection scale
#'   (default 0.03 log10).
#' @param low_end_levels Integer. Most dilute levels examined (default 3).
#' @param low_end_sides `"both"` (default), `"high"` or `"low"`.
#' @param low_end_max_per_curve Integer. Most wells flagged per curve, largest
#'   |z| first; 0 = no cap (default 2).
#' @param low_end_min_plates Integer. Plates needed for the cross-plate rule
#'   (default 6); smaller groups use the within-curve fallback.
#' @param min_plates_per_level Integer. Plates a level needs to be examined
#'   by the cross-plate rule (default 5).
#' @param fallback_ranks Integer. Most dilute levels the fallback compares
#'   against (default 5).
#' @param fallback_extra_sd Numeric. Added to `low_end_sd` for the fallback
#'   (default 1).
#' @param curve_col,dilution_col,include_col Column names. Larger dilution =
#'   more dilute.
#'
#' @return A data frame of flagged wells (zero rows when none): `row` (index
#'   into `data`), `curve_id`, `dilution`, `rank_dilute`, `side`, `z`,
#'   `deviation` (detection scale) and `method` (`"cross_plate"` or
#'   `"within_curve"`). Attribute `assessment` has one row per curve:
#'   `curve_id`, `assessed`, `method`, `reason`, `n_flagged`; attribute
#'   `group` has `n_plates`, `sigma`, `method`.
#' @export
detect_low_end <- function(data, response_variable, is_log_response = TRUE,
                           offset = 0, low_end_sd = 4, low_end_min_sd = 0.03,
                           low_end_levels = 3L, low_end_sides = "both",
                           low_end_max_per_curve = 2L, low_end_min_plates = 6L,
                           min_plates_per_level = 5L, fallback_ranks = 5L,
                           fallback_extra_sd = 1, curve_col = "curve_id",
                           dilution_col = "dilution", include_col = "included") {
  sides <- .low_sides(low_end_sides)
  stopifnot(is.numeric(low_end_sd), low_end_sd > 0, low_end_min_sd >= 0)
  cv  <- .hook_curve(data, curve_col)
  dil <- round(as.numeric(data[[dilution_col]]), 6)
  y   <- .hook_scale(as.numeric(data[[response_variable]]), is_log_response, offset)
  inc <- .included_mask(data, include_col) & is.finite(y) & is.finite(dil)
  curves <- unique(cv)
  empty <- data.frame(row = integer(0), curve_id = character(0), dilution = numeric(0),
                      rank_dilute = integer(0), side = character(0), z = numeric(0),
                      deviation = numeric(0), method = character(0),
                      stringsAsFactors = FALSE)
  assess <- data.frame(curve_id = curves, assessed = FALSE, method = NA_character_,
                       reason = NA_character_, n_flagged = 0L, stringsAsFactors = FALSE)
  hits <- list()

  # per curve x level mean on the detection scale
  key <- paste(cv, dil)
  keep <- inc
  cell <- tapply(y[keep], list(cv[keep], dil[keep]), mean)

  n_plates <- length(unique(cv[inc]))
  grp <- list(n_plates = n_plates, sigma = NA_real_, method = NA_character_)

  if (n_plates >= low_end_min_plates) {
    lv_all <- sort(unique(dil[inc]), decreasing = TRUE)
    cnt <- colSums(is.finite(cell))
    lv <- lv_all[cnt[as.character(lv_all)] >= min_plates_per_level]
    L <- utils::head(lv, as.integer(low_end_levels))
    if (length(L) >= 3L) {
      m <- cell[, as.character(L), drop = FALSE]
      m <- m[rowSums(is.finite(m)) > 0, , drop = FALSE]
      res <- .low_polish(m)
      s <- 1.4826 * stats::median(abs(res), na.rm = TRUE)
      sg <- max(if (is.finite(s)) s else 0, low_end_min_sd)
      grp$sigma <- sg; grp$method <- "cross_plate"
      zz <- res / sg
      idx <- which(is.finite(zz) & ((("high" %in% sides) & zz > low_end_sd) |
                                    (("low" %in% sides) & zz < -low_end_sd)), arr.ind = TRUE)
      for (i in seq_len(nrow(idx))) {
        cid <- rownames(m)[idx[i, 1]]; dv <- as.numeric(colnames(m)[idx[i, 2]])
        rows <- which(cv == cid & dil == dv & inc)
        hits[[length(hits) + 1L]] <- data.frame(
          row = rows, curve_id = cid, dilution = dv,
          rank_dilute = match(dv, lv_all), side = if (zz[idx[i, 1], idx[i, 2]] > 0) "high" else "low",
          z = zz[idx[i, 1], idx[i, 2]], deviation = res[idx[i, 1], idx[i, 2]],
          method = "cross_plate", stringsAsFactors = FALSE)
      }
      ok <- rownames(m)
      assess$assessed[assess$curve_id %in% ok] <- TRUE
      assess$method[assess$curve_id %in% ok] <- "cross_plate"
      assess$reason[!assess$curve_id %in% ok] <- "no examined level"
    } else {
      assess$reason <- "fewer than 3 levels with enough plates"
    }
  }

  if (is.na(grp$method)) {
    # within-curve fallback (small groups, or no usable cross-plate levels)
    grp$method <- "within_curve"
    thr <- low_end_sd + fallback_extra_sd
    for (cid in curves) {
      sel <- which(cv == cid & inc)
      lev <- sort(unique(dil[sel]), decreasing = TRUE)
      tl <- utils::head(lev, as.integer(fallback_ranks))
      if (length(tl) < 4L) { assess$reason[assess$curve_id == cid] <- "too few levels"; next }
      v <- vapply(tl, function(d) mean(y[sel][dil[sel] == d]), numeric(1))
      assess$assessed[assess$curve_id == cid] <- TRUE
      assess$method[assess$curve_id == cid] <- "within_curve"
      for (r in seq_len(min(as.integer(low_end_levels), length(tl)))) {
        oth <- v[-r]
        if (length(oth) < 3L) next
        med <- stats::median(oth)
        sg <- max(1.4826 * stats::median(abs(oth - med)), low_end_min_sd)
        zz <- (v[r] - med) / sg
        if ((zz > thr && "high" %in% sides) || (zz < -thr && "low" %in% sides))
          hits[[length(hits) + 1L]] <- data.frame(
            row = which(cv == cid & dil == tl[r] & inc), curve_id = cid, dilution = tl[r],
            rank_dilute = r, side = if (zz > 0) "high" else "low", z = zz,
            deviation = v[r] - med, method = "within_curve", stringsAsFactors = FALSE)
      }
    }
  }

  out <- if (length(hits)) do.call(rbind, hits) else empty
  if (nrow(out) && low_end_max_per_curve > 0) {
    out <- out[order(out$curve_id, -abs(out$z)), ]
    lvl <- unique(out[, c("curve_id", "dilution", "z")])
    lvl <- lvl[order(lvl$curve_id, -abs(lvl$z)), ]
    lvl$ord <- stats::ave(seq_len(nrow(lvl)), lvl$curve_id, FUN = seq_along)
    keep_l <- paste(lvl$curve_id, lvl$dilution)[lvl$ord <= low_end_max_per_curve]
    out <- out[paste(out$curve_id, out$dilution) %in% keep_l, ]
  }
  rownames(out) <- NULL
  nf <- table(unique(out[, c("curve_id", "dilution")])$curve_id)
  assess$n_flagged <- as.integer(nf[assess$curve_id]); assess$n_flagged[is.na(assess$n_flagged)] <- 0L
  assess$reason[assess$assessed] <- NA_character_
  attr(out, "assessment") <- assess
  attr(out, "group") <- grp
  attr(out, "rule_version") <- LOW_END_RULE_VERSION
  out
}

#' Mask the Flagged Low-End Wells
#'
#' Sets `included = FALSE` and `exclusion_reason = "low_spike"` for the flagged
#' wells, unless that would leave fewer than `max(min_levels, n_params + 1)`
#' included levels on the curve (then that curve's flags are left unmasked and
#' recorded with `guard = "min_levels"`).
#'
#' @param data The frame passed to [detect_low_end()].
#' @param flags Output of [detect_low_end()].
#' @param n_params,min_levels Guard, as in [hook_mask()].
#' @param reason_col,include_col,dilution_col,curve_col Column names.
#' @return `data` with masks applied and `attr(., "low_end_summary")`: the
#'   flags plus `masked` (logical) and `guard`; `attr(., "low_end_assessment")`.
#' @export
low_end_mask <- function(data, flags, n_params = 5L, min_levels = 5L,
                         curve_col = "curve_id", dilution_col = "dilution",
                         include_col = "included", reason_col = "exclusion_reason") {
  if (!(include_col %in% names(data))) data[[include_col]] <- TRUE
  inc0 <- .included_mask(data, include_col)
  if (!(reason_col %in% names(data)))
    data[[reason_col]] <- ifelse(inc0, "none", "masked")
  cv  <- .hook_curve(data, curve_col)
  dil <- round(as.numeric(data[[dilution_col]]), 6)
  keep_min <- max(as.integer(min_levels), as.integer(n_params) + 1L)
  flags$masked <- rep(FALSE, nrow(flags)); flags$guard <- rep("none", nrow(flags))
  for (cid in unique(flags$curve_id)) {
    fi <- which(flags$curve_id == cid)
    n_lv <- length(unique(dil[cv == cid & inc0 & is.finite(dil)]))
    n_drop <- length(unique(flags$dilution[fi]))
    if (n_lv - n_drop < keep_min) { flags$guard[fi] <- "min_levels"; next }
    data[[include_col]][flags$row[fi]] <- FALSE
    data[[reason_col]][flags$row[fi]]  <- "low_spike"
    flags$masked[fi] <- TRUE
  }
  attr(flags, "rule_version") <- LOW_END_RULE_VERSION
  asm <- attr(flags, "assessment")
  attr(data, "low_end_summary") <- flags
  attr(data, "low_end_assessment") <- asm
  data
}

#' Detect (and Optionally Mask) Low-End Wells in One Step
#'
#' @inheritParams detect_low_end
#' @param low_end_handling One of [LOW_END_HANDLING]. `"none"` returns `data`
#'   untouched with empty attributes; `"flag"` records flags only; `"mask"`
#'   also masks them.
#' @inheritParams low_end_mask
#' @param ... Passed on to [detect_low_end()].
#' @param reason_col Name of the column that records why a well is excluded
#'   (default `"exclusion_reason"`).
#' @return `data` with `attr(., "low_end_summary")` and
#'   `attr(., "low_end_assessment")`.
#' @export
apply_low_end <- function(data, response_variable, is_log_response = TRUE,
                          low_end_handling = "flag", offset = 0, n_params = 5L,
                          min_levels = 5L, ..., curve_col = "curve_id",
                          dilution_col = "dilution", include_col = "included",
                          reason_col = "exclusion_reason") {
  mode <- resolve_low_end_handling(low_end_handling)
  if (mode == "none") return(data)
  fl <- detect_low_end(data, response_variable, is_log_response = is_log_response,
                       offset = offset, ..., curve_col = curve_col,
                       dilution_col = dilution_col, include_col = include_col)
  if (mode == "flag") {
    fl$masked <- rep(FALSE, nrow(fl)); fl$guard <- rep("none", nrow(fl))
    attr(data, "low_end_summary") <- fl
    attr(data, "low_end_assessment") <- attr(fl, "assessment")
    return(data)
  }
  low_end_mask(data, fl, n_params = n_params, min_levels = min_levels,
               curve_col = curve_col, dilution_col = dilution_col,
               include_col = include_col, reason_col = reason_col)
}
