# =============================================================================
# diag_contract.R -- the data contract for the tables added in schema 0.9.0:
# stored fit diagnostics and pattern results, the card library, the schema
# ledger and the schema help notes.
#
# inst/sql/calib_schema.sql holds the DDL; this file holds the same definition in
# a form code can check against (the worker before writing, a dependent with
# check_schema(), the help pages). A test keeps the two in step.
# =============================================================================

.DIAG_TABLES <- c(run = "calib_diag_run", curve = "calib_diag_curve", group = "calib_diag_group",
                  pattern = "calib_diag_pattern", finding = "calib_diag_finding",
                  action = "calib_diag_action", rules = "calib_diag_rules",
                  card = "calib_diag_card", topic = "calib_diag_topic")

.diag_contract_rows <- function() {
  r <- function(table, column, type, key, nullable, description, added_in = "0.9.0")
    data.frame(table = table, column = column, type = type, key = key, nullable = nullable,
               added_in = added_in, description = description, stringsAsFactors = FALSE)
  rbind(
    # ---- calib_diag_run: one row per evaluation of an experiment (metadata only) ----
    r("run", "run_id", "bigint", TRUE, FALSE, "Identifier of the evaluation, given by the database."),
    r("run", "project_id", "integer", FALSE, FALSE, "Project of the experiment."),
    r("run", "study_accession", "character varying", FALSE, FALSE, "Study of the experiment."),
    r("run", "experiment_accession", "character varying", FALSE, FALSE, "Experiment that was evaluated."),
    r("run", "is_current", "boolean", FALSE, FALSE, "True for the one evaluation of the experiment that the app shows; at most one per experiment."),
    r("run", "created_at", "timestamptz", FALSE, FALSE, "Time the evaluation was written."),
    r("run", "status", "text", FALSE, FALSE, "ok, or failed (the error is then in error and the earlier current run stays in place)."),
    r("run", "error", "text", FALSE, TRUE, "Message of a failed evaluation."),
    r("run", "seconds", "double precision", FALSE, TRUE, "Seconds the evaluation took."),
    r("run", "input_hash", "text", FALSE, FALSE, "Fingerprint of everything the evaluation used; a different value means the stored result is out of date."),
    r("run", "fit_fingerprint", "text", FALSE, TRUE, "Fingerprint of the stored fits that were evaluated."),
    r("run", "settings_fingerprint", "text", FALSE, TRUE, "Fingerprint of the settings that applied to the experiment."),
    r("run", "fits_latest_at", "timestamptz", FALSE, TRUE, "Latest creation time among the stored fits of the experiment when the evaluation ran; a reader compares it with the value now (0.10.0)."),
    r("run", "fits_row_count", "bigint", FALSE, TRUE, "Number of stored fit rows of the experiment when the evaluation ran (0.10.0)."),
    r("run", "settings_latest_at", "timestamptz", FALSE, TRUE, "Latest update time among the settings that applied when the evaluation ran (0.10.0)."),
    r("run", "settings_row_count", "bigint", FALSE, TRUE, "Number of settings rows that applied when the evaluation ran (0.10.0)."),
    r("run", "rule_version", "text", FALSE, FALSE, "Version of the rule set; selects the card library rows that match this run."),
    r("run", "report_version", "text", FALSE, TRUE, "Version of the fit diagnostic report."),
    r("run", "engine_version", "text", FALSE, TRUE, "Version of the package that did the evaluation."),
    r("run", "thresholds_hash", "text", FALSE, TRUE, "Fingerprint of the thresholds in force."),
    r("run", "available_json", "jsonb", FALSE, TRUE, "What data the evaluation could use, as JSON."),
    r("run", "n_curves", "integer", FALSE, TRUE, "Number of curves evaluated."),
    r("run", "source_job_id", "varchar(64)", FALSE, TRUE, "Compute job that triggered the evaluation."),
    r("run", "trigger", "text", FALSE, TRUE, "What started the evaluation: after a fit job, a settings change, a button, or publishing the rules."),
    r("run", "details_pruned", "boolean", FALSE, FALSE, "True once the detail rows of an older evaluation were removed; the run row stays."),
    # ---- calib_diag_curve: one row per curve and method of a run ----
    r("curve", "run_id", "bigint", TRUE, FALSE, "The evaluation (FK to calib_diag_run)."),
    r("curve", "curve_id", "bigint", TRUE, FALSE, "The curve (FK to curve_lookup). The basis of every diagnostic."),
    r("curve", "method", "text", TRUE, FALSE, "Calibration engine: frequentist or bayesian."),
    r("curve", "fit_job_id", "varchar(64)", FALSE, TRUE, "Compute job that made the fit the diagnostics describe."),
    r("curve", "is_fallback", "boolean", FALSE, TRUE, "True if the curve was fitted by a fallback model."),
    r("curve", "basis_group_size", "integer", FALSE, TRUE, "Number of curves fitted together with this one (its fit group)."),
    r("curve", "detail_json", "jsonb", FALSE, TRUE, "The curve's own detail (settings, sampler table, standard strength, its own plate's figures). The part shared by the curves fitted together is NOT copied here: it is one row of calib_diag_group, found through its fit_job_id (0.11.0)."),
    # ---- calib_diag_group: the part shared by the curves fitted together, stored ONCE (0.11.0) ----
    # This is the one diagnostics table that is not keyed by curve_id. It exists because copying the
    # shared part onto every member curve made a run 6 to 8 times larger (measured on six experiments).
    r("group", "run_id", "bigint", TRUE, FALSE, "The evaluation (FK to calib_diag_run, deleted with it).", "0.11.0"),
    r("group", "multiplate_group_id", "uuid", TRUE, FALSE, "The group of curves fitted together, as curve_lookup.multiplate_group_id gives it. Not a foreign key: curve_lookup holds one row per curve, so the value repeats there.", "0.11.0"),
    r("group", "method", "text", TRUE, FALSE, "Calibration engine: frequentist or bayesian.", "0.11.0"),
    r("group", "fit_job_id", "varchar(64)", TRUE, FALSE, "Compute job that made the fit of this group and method. Part of the key: a group fitted in several jobs (plates submitted in batches) has one row per job, and a curve finds its row by its own fit_job_id.", "0.11.0"),
    r("group", "n_curves", "integer", FALSE, TRUE, "Number of curves of the group in this evaluation.", "0.11.0"),
    r("group", "group_json", "jsonb", FALSE, TRUE, "The detail shared by the curves of the group (per-plate parameters, the population terms, the sampler table of the group). A curve finds it by its multiplate_group_id in curve_lookup and its method.", "0.11.0"),
    # ---- calib_diag_pattern: one row per curve, method and pattern ----
    r("pattern", "run_id", "bigint", TRUE, FALSE, "The evaluation."),
    r("pattern", "curve_id", "bigint", TRUE, FALSE, "The curve (FK to curve_lookup, and to calib_diag_curve with run_id and method)."),
    r("pattern", "method", "text", TRUE, FALSE, "Calibration engine."),
    r("pattern", "pattern", "text", TRUE, FALSE, "Pattern identifier, for example P1 to P9 for the upper end and L1 to L10 for the lower end."),
    r("pattern", "basis", "text", FALSE, FALSE, "Where the result was computed: curve (for this curve) or fit group (for the curves fitted together, copied onto each member)."),
    r("pattern", "level", "text", FALSE, TRUE, "How strongly the pattern applies."),
    r("pattern", "evidence_label", "text", FALSE, TRUE, "How well supported the reading is: Shown, Supported, Hypothesis or Convention."),
    r("pattern", "evidence_json", "jsonb", FALSE, TRUE, "The evidence the detector used, as JSON."),
    r("pattern", "reason", "text", FALSE, TRUE, "Plain-language reason for the level."),
    r("pattern", "needs_missing", "text", FALSE, TRUE, "What the detector needed and did not have."),
    r("pattern", "assess", "text", FALSE, TRUE, "What to assess next."),
    # ---- calib_diag_finding: one row per curve, method and finding ----
    r("finding", "run_id", "bigint", TRUE, FALSE, "The evaluation."),
    r("finding", "curve_id", "bigint", TRUE, FALSE, "The curve (FK to curve_lookup, and to calib_diag_curve with run_id and method)."),
    r("finding", "method", "text", TRUE, FALSE, "Calibration engine."),
    r("finding", "finding", "text", TRUE, FALSE, "Finding identifier."),
    r("finding", "basis", "text", FALSE, FALSE, "curve, fit group or experiment: the grain the finding was made at, before it was copied onto this curve."),
    r("finding", "severity", "text", FALSE, TRUE, "How serious the finding is."),
    r("finding", "message", "text", FALSE, TRUE, "The finding in plain language."),
    r("finding", "evidence", "text", FALSE, TRUE, "The figures behind the finding, as text."),
    r("finding", "action", "text", FALSE, TRUE, "What to do about it."),
    r("finding", "card", "text", FALSE, TRUE, "The card the finding points to."),
    r("finding", "short_message", "text", FALSE, TRUE, "A one-line form of the finding for the strip and the overview."),
    # ---- calib_diag_action: one row per curve, method and strategy action ----
    r("action", "run_id", "bigint", TRUE, FALSE, "The evaluation."),
    r("action", "curve_id", "bigint", TRUE, FALSE, "The curve (FK to curve_lookup, and to calib_diag_curve with run_id and method)."),
    r("action", "method", "text", TRUE, FALSE, "Calibration engine."),
    r("action", "priority", "integer", TRUE, FALSE, "Order of the action: 1 is first."),
    r("action", "action", "text", TRUE, FALSE, "What to do."),
    r("action", "basis", "text", FALSE, FALSE, "curve, fit group or experiment: the grain the action was made at."),
    r("action", "why", "text", FALSE, TRUE, "Why the action is suggested."),
    # ---- calib_diag_rules: one row per published rule version ----
    r("rules", "rule_version", "text", TRUE, FALSE, "Version of the rule set."),
    r("rules", "report_version", "text", FALSE, TRUE, "Version of the fit diagnostic report the rules belong to."),
    r("rules", "engine_version", "text", FALSE, TRUE, "Version of the package that published the rules."),
    r("rules", "published_at", "timestamptz", FALSE, FALSE, "Time the rules were published."),
    r("rules", "thresholds_json", "jsonb", FALSE, TRUE, "Every threshold with its value, source, label and status."),
    r("rules", "finding_map_json", "jsonb", FALSE, TRUE, "For each finding, the cards it points to and its short message."),
    r("rules", "pattern_keys_json", "jsonb", FALSE, TRUE, "The key piece of evidence of each pattern."),
    # ---- calib_diag_card: one row per rule version and card ----
    r("card", "rule_version", "text", TRUE, FALSE, "Rule version (FK to calib_diag_rules)."),
    r("card", "card_id", "text", TRUE, FALSE, "Card identifier."),
    r("card", "card_end", "text", FALSE, FALSE, "The curve end the card is about: upper or lower."),
    r("card", "title", "text", FALSE, TRUE, "Card title."),
    r("card", "in_brief", "text", FALSE, TRUE, "The card in a few sentences."),
    r("card", "summary", "text", FALSE, TRUE, "Longer summary."),
    r("card", "first_check", "text", FALSE, TRUE, "The first thing to check."),
    r("card", "evidence_labels", "text", FALSE, TRUE, "The evidence labels of the card's mechanisms."),
    r("card", "assess", "text", FALSE, TRUE, "What to assess."),
    r("card", "card_json", "jsonb", FALSE, TRUE, "The whole card: mechanisms with their labels, signature, rows, detector thresholds and references."),
    # ---- calib_diag_topic: one row per rule version and help topic ----
    r("topic", "rule_version", "text", TRUE, FALSE, "Rule version (FK to calib_diag_rules)."),
    r("topic", "topic_id", "text", TRUE, FALSE, "Help topic identifier: patterns.<id>, patterns.index, or a literature note a card cites."),
    r("topic", "title", "text", FALSE, TRUE, "Topic title."),
    r("topic", "category", "text", FALSE, TRUE, "Group the topic is shown under."),
    r("topic", "body_md", "text", FALSE, TRUE, "The topic text in Markdown.")
  )
}

.ledger_contract_rows <- function() {
  r <- function(table, column, type, key, nullable, description)
    data.frame(table = table, column = column, type = type, key = key, nullable = nullable,
               added_in = "0.9.0", description = description, stringsAsFactors = FALSE)
  rbind(
    r("ledger", "id", "bigint", TRUE, FALSE, "Row identifier, given by the database."),
    r("ledger", "kind", "text", FALSE, FALSE, "snapshot (a load of the snapshot), generated (an applied generated script) or data."),
    r("ledger", "schema_version", "text", FALSE, FALSE, "The schema version in force after this step."),
    r("ledger", "curvercore_version", "text", FALSE, TRUE, "Version of curveRcore that produced the step."),
    r("ledger", "snapshot_sha256", "text", FALSE, TRUE, "Checksum of the snapshot files the step used."),
    r("ledger", "source_fingerprint", "text", FALSE, TRUE, "Structure fingerprint of the database a generated script was made for."),
    r("ledger", "review_pending", "integer", FALSE, FALSE, "Number of REVIEW blocks left unapplied when the script ran."),
    r("ledger", "note", "text", FALSE, TRUE, "Free note."),
    r("ledger", "applied_at", "timestamptz", FALSE, FALSE, "Time the step was applied."),
    r("ledger", "applied_by", "text", FALSE, FALSE, "Database user who applied it."),
    r("help", "help_id", "bigint", TRUE, FALSE, "Row identifier, given by the database. A note is unique per (contract_version, table_name, column_name), with an empty column counted as the table note."),
    r("help", "contract_version", "text", FALSE, FALSE, "curveRcore version that wrote the note."),
    r("help", "schema_version", "text", FALSE, FALSE, "Schema version in force."),
    r("help", "table_name", "text", FALSE, FALSE, "The table."),
    r("help", "column_name", "text", FALSE, TRUE, "The column; empty on the table-level note."),
    r("help", "ordinal", "integer", FALSE, TRUE, "Position of the column in the table."),
    r("help", "data_type", "text", FALSE, TRUE, "Type, read from the database when the note was published."),
    r("help", "nullable", "boolean", FALSE, TRUE, "Whether the column may be empty."),
    r("help", "key_position", "integer", FALSE, TRUE, "Position in the primary key; empty if not part of it."),
    r("help", "fk_target", "text", FALSE, TRUE, "Table and column a foreign key points to."),
    r("help", "added_in", "text", FALSE, TRUE, "Version that added the column."),
    r("help", "scope", "text", FALSE, TRUE, "Model or group the column belongs to."),
    r("help", "summary", "text", FALSE, TRUE, "The first line the help page shows."),
    r("help", "body_md", "text", FALSE, TRUE, "The full note in Markdown."),
    r("help", "published_at", "timestamptz", FALSE, FALSE, "Time the note was written.")
  )
}

#' Check rows of a diagnostics table before writing them
#'
#' Verifies that a data frame destined for one of the stored diagnostics tables
#' (`calib_diag_run`, `calib_diag_curve`, `calib_diag_group`, `calib_diag_pattern`,
#' `calib_diag_finding`, `calib_diag_action`, or the card library tables
#' `calib_diag_rules`, `calib_diag_card`, `calib_diag_topic`) contains no column the
#' contract does not know, has every key and non-nullable column filled, holds only
#' allowed values where a column has a fixed vocabulary, and has no duplicate keys.
#' Columns the database fills in (`run_id` of a new run, `pattern_row_id`,
#' `created_at`, `is_current`, `details_pruned`, `published_at`) may be absent.
#' Every result table is keyed by `curve_id` and `method` (the basis rule, see
#' [calib_grain()]), except `calib_diag_group` (keyed by `multiplate_group_id` and `method`). Stops
#' with a message listing the problems, so a bad batch is caught before it reaches
#' the database.
#'
#' @param x Data frame of rows to be written.
#' @param table One of `"run"`, `"curve"`, `"group"`, `"pattern"`, `"finding"`, `"action"`,
#'   `"rules"`, `"card"`, `"topic"`.
#' @return `x`, invisibly, if it conforms.
#' @seealso [calib_contract()]
#' @export
validate_diag_table <- function(x, table = c("run", "curve", "group", "pattern", "finding",
                                             "action", "rules", "card", "topic")) {
  table <- match.arg(table)
  ct <- .diag_contract_rows(); ct <- ct[ct$table == table, , drop = FALSE]
  problems <- character()
  unknown <- setdiff(names(x), ct$column)
  if (length(unknown))
    problems <- c(problems, paste0("unknown column(s): ", paste(unknown, collapse = ", ")))
  filled <- c("created_at", "is_current", "details_pruned", "published_at")
  if (table == "run") filled <- c(filled, "run_id")
  need <- setdiff(ct$column[ct$key | !ct$nullable], filled)
  miss <- setdiff(need, names(x))
  if (length(miss))
    problems <- c(problems, paste0("missing required column(s): ", paste(miss, collapse = ", ")))
  for (cn in intersect(need, names(x)))
    if (anyNA(x[[cn]]))
      problems <- c(problems, paste0("required column '", cn, "' has missing values"))
  vocab <- list(status = c("ok", "failed"), card_end = c("upper", "lower"),
                method = c("frequentist", "bayesian"))
  if (table == "pattern") vocab$basis <- c("curve", "fit group")
  if (table %in% c("finding", "action")) vocab$basis <- c("curve", "fit group", "experiment")
  for (cn in intersect(names(vocab), names(x))) {
    v <- unique(as.character(x[[cn]])); bad <- setdiff(v[!is.na(v)], vocab[[cn]])
    if (length(bad))
      problems <- c(problems, paste0("column '", cn, "' holds value(s) not allowed: ", paste(bad, collapse = ", ")))
  }
  keycols <- if (table == "run") character() else intersect(ct$column[ct$key], names(x))
  if (length(keycols) && all(ct$column[ct$key] %in% names(x)) && anyDuplicated(x[keycols]) && !length(miss))
    problems <- c(problems, paste0("duplicate (", paste(keycols, collapse = ", "), ") rows"))
  if (length(problems))
    stop("validate_diag_table(", table, "): ", paste(problems, collapse = "; "), call. = FALSE)
  invisible(x)
}
