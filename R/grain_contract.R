# =============================================================================
# grain_contract.R -- THE BASIS RULE, declared for every table of the schema.
#
#   curve_id of curve_lookup is the basis of every per-fit result. A table that
#   holds a result about a fit is keyed by curve_id (and by method where a curve
#   has more than one fit). Nothing is stored at a broader grain, with ONE reviewed exception
#   (calib_diag_group, 0.11.0: the part shared by a fit group, stored once), and nothing
#   recreates curve_lookup or copies its columns.
#
# This file says what grain each table has. A test (test-grain_contract.R) reads the
# snapshot and fails when a table has no declared grain, when a table declared
# per curve lacks curve_id (or method), when a table with a curve_id column is
# declared an exemption, when the foreign key to curve_lookup differs from what is
# recorded here, when a table copies a column of curve_lookup that is not recorded
# here, and when the declaration changes without its pinned digest being changed in
# the same commit. Moving away from curve_id as the basis is a major act: it needs a
# reviewed edit of this file, a "Contract change" section in NEWS.md and a version
# number that marks it.
# =============================================================================

# grain: "basis" (curve_lookup itself), "curve" (one row per curve_id),
#        "curve_method" (one row per curve_id and method),
#        "group_method" (one row per multiplate_group_id, method and fit job (the fit unit): a result SHARED by the curves fitted together,
#                        stored once instead of copied onto every member curve; 0.11.0, a reviewed exception, see NEWS),
#        "exempt" (not a per-fit result; reason given)
# fk:    "declared" (a foreign key to curve_lookup(curve_id) is in the snapshot),
#        "none today" (the column exists, no foreign key is declared; recorded, not forced), "" (no curve_id)
# copies: columns of curve_lookup (other than curve_id and created_at, a row's own time) the table also holds
.grain_rows <- function() {
  g <- function(table, grain, fk = "", copies = "", reason = "")
    data.frame(table = table, grain = grain, fk_to_lookup = fk, copies_lookup = copies,
               reason = reason, stringsAsFactors = FALSE)
  raw <- "Raw assay table: keyed by plate, sample or study; the curve registry is built from it."
  rbind(
    g("curve_lookup", "basis", reason = "The registry itself: one row per curve_id, the basis of every per-fit result."),
    # ---- per curve ----
    g("calib_recalc_flag", "curve", "none today"),
    # ---- per curve and method ----
    g("calib_fit", "curve_method", "declared"),
    g("calib_param", "curve_method", "none today"),
    g("calib_loo", "curve_method", "none today"),
    g("calib_gate", "curve_method", "none today"),
    g("calib_hyperparam", "curve_method", "none today"),
    g("calib_draws", "curve_method", "none today"),
    g("calib_fit_diag", "curve_method", "none today"),
    g("calib_diagnostics", "curve_method", "declared"),
    g("calib_grid", "curve_method", "declared"),
    g("calib_samples", "curve_method", "declared"),
    g("calib_weights", "curve_method", "declared"),
    g("calib_standards", "curve_method", "none today", "mask_reason"),
    g("calib_controls", "curve_method", "declared", "source,mask_reason"),
    g("calib_blanks", "curve_method", "none today", "mask_reason"),
    g("calib_diag_curve", "curve_method", "declared"),
    g("calib_diag_pattern", "curve_method", "declared"),
    g("calib_diag_finding", "curve_method", "declared"),
    g("calib_diag_action", "curve_method", "declared"),
    # ---- per multiplate group and method: the one reviewed exception to curve_id as the key (0.11.0) ----
    g("calib_diag_group", "group_method", reason = "The detail shared by the curves fitted together, stored once per run, multiplate_group_id, method and fit job because copying it onto every member curve made a run 6 to 8 times larger (measured). The curve rows reference it through curve_lookup.multiplate_group_id; no curve_lookup column is copied."),
    # ---- exemptions, each with its reason ----
    g("calib_diag_run", "exempt", reason = "Run header: metadata of one evaluation (hash, versions, status, stamps). It holds no diagnostic result; every result is keyed by run_id, curve_id and method."),
    g("calib_diag_rules", "exempt", reason = "Reference table: the card library, one row per rule version."),
    g("calib_diag_card", "exempt", reason = "Reference table: the card library, one row per rule version and card."),
    g("calib_diag_topic", "exempt", reason = "Reference table: the help topics, one row per rule version and topic."),
    g("calib_run", "exempt", reason = "Job ledger: one row per compute run of a method; a run produces fits, it is not a result about one."),
    g("calib_weights_fit", "exempt", reason = "One row per fitted precision-weight model; the weights of each curve are in calib_weights."),
    g("calib_settings", "exempt", reason = "Settings: a cascade by project, study, experiment, feature and antigen, not a result."),
    g("calib_settings_meta", "exempt", reason = "Settings support table."),
    g("calib_settings_migration_log", "exempt", reason = "Log of settings migrations."),
    g("calib_settings_studycfg_log", "exempt", reason = "Log of study configuration changes."),
    g("control_reference", "exempt", reason = "Reference table: assigned values and limits of the control materials."),
    g("schema_migrations", "exempt", reason = "The schema ledger."),
    g("schema_version", "exempt", reason = "The schema version record."),
    g("calib_schema_help", "exempt", reason = "Notes on the tables and columns."),
    g("annotation_analyte", "exempt", reason = raw), g("annotation_level", "exempt", reason = raw),
    g("annotation_order", "exempt", reason = raw), g("xmap_antigen_family", "exempt", reason = raw),
    g("xmap_buffer", "exempt", reason = raw), g("xmap_header", "exempt", reason = raw),
    g("xmap_control", "exempt", reason = raw), g("xmap_sample", "exempt", reason = raw),
    g("xmap_standard", "exempt", reason = raw), g("xmap_planned_visit", "exempt", reason = raw),
    g("xmap_users", "exempt", reason = "Users of the assay data."),
    g("source_alias", "exempt", reason = "Reference table: aliases of sample sources."),
    g("project_access_keys", "exempt", reason = "Access control (schema madi_lumi_users)."),
    g("project_users", "exempt", reason = "Access control (schema madi_lumi_users)."),
    g("projects", "exempt", reason = "Project registry (schema madi_lumi_users).")
  )
}

#' The declared grain of every table: the basis rule
#'
#' **`curve_id` of `curve_lookup` is the basis of every per-fit result.** A table
#' that holds a result about a fit is keyed by `curve_id` (and by `method` where a
#' curve has more than one fit). Nothing is stored at a broader grain, with ONE reviewed
#' exception (`calib_diag_group`, 0.11.0: the part shared by a fit group, stored once), and nothing
#' recreates `curve_lookup` or copies its columns. This function returns the grain
#' declared for every table of the schema snapshot; a test fails when a table has no
#' declared grain, when a table declared per curve lacks `curve_id` (or `method`),
#' when a table with a `curve_id` column is declared an exemption, when the
#' foreign key to `curve_lookup` differs from what is recorded, when a table copies
#' a column of `curve_lookup` that is not recorded, and when the declaration changes
#' without the pinned digest in the test changing in the same commit.
#'
#' Moving away from `curve_id` as the basis is a major act. It needs a reviewed edit
#' of the declaration, a "Contract change" section in `NEWS.md` and a version
#' number that marks it.
#'
#' @section Grains:
#' `basis` is `curve_lookup` itself; `curve` is one row per `curve_id`;
#' `curve_method` is one row per `curve_id` and `method`; `group_method` is one row per
#' `multiplate_group_id`, `method` and fit job (the fit unit), a result shared by the curves fitted together and
#' stored once (`calib_diag_group`, 0.11.0, the one reviewed exception); `exempt` is not a per-fit
#' result (the run header, the card library, settings, the ledger, the raw assay
#' tables), with the reason given.
#'
#' @section Foreign keys:
#' `fk_to_lookup` is `"declared"` when the snapshot has a foreign key from
#' `curve_id` to `curve_lookup`, and `"none today"` when the column exists without
#' one. Nine tables are recorded as `"none today"`; this is a record, not a decision
#' to leave them so. Adding the keys is a separate change that needs a check of the
#' production data first.
#'
#' @return A data frame with `table`, `grain`, `fk_to_lookup`, `copies_lookup`
#'   (columns of `curve_lookup`, other than `curve_id` and `created_at`, that the
#'   table also holds) and `reason`.
#' @seealso [calib_contract()]
#' @examples
#' table(calib_grain()$grain)
#' calib_grain()[calib_grain()$grain == "exempt", c("table", "reason")][1:3, ]
#' @export
calib_grain <- function() {
  x <- .grain_rows()
  x <- x[order(x$grain != "basis", x$grain, x$table, method = "radix"), , drop = FALSE]
  rownames(x) <- NULL
  x
}
