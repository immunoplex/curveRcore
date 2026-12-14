# Package index

## Forward Models

Five canonical sigmoid/saturation model functions.

- [`available_models()`](https://immunoplex.github.io/curveRcore/reference/available_models.md)
  : List all available model names
- [`model_params()`](https://immunoplex.github.io/curveRcore/reference/model_params.md)
  : Model registry: parameter names for each model family
- [`build_nls_formulas()`](https://immunoplex.github.io/curveRcore/reference/build_nls_formulas.md)
  : Build NLS Formulas for Candidate Models
- [`gompertz4()`](https://immunoplex.github.io/curveRcore/reference/gompertz4.md)
  : Four-Parameter Gompertz Forward Function
- [`logistic4()`](https://immunoplex.github.io/curveRcore/reference/logistic4.md)
  : Four-Parameter Logistic (4PL) Forward Function
- [`logistic5()`](https://immunoplex.github.io/curveRcore/reference/logistic5.md)
  : Five-Parameter Logistic (5PL) Forward Function
- [`loglogistic4()`](https://immunoplex.github.io/curveRcore/reference/loglogistic4.md)
  : Four-Parameter Log-Logistic (Dose-Response) Forward Function
- [`loglogistic5()`](https://immunoplex.github.io/curveRcore/reference/loglogistic5.md)
  : Five-Parameter Generalised Logistic (Richards) Forward Function
- [`adaptive_constraint_profile()`](https://immunoplex.github.io/curveRcore/reference/adaptive_constraint_profile.md)
  : Build an Adaptive Constraint Profile from Observed Data
- [`validate_fixed_lower_asymptote()`](https://immunoplex.github.io/curveRcore/reference/validate_fixed_lower_asymptote.md)
  : Validate a Fixed Lower Asymptote Before Log Transformation

## Settings & Configuration

Constructor functions for fit settings objects.

- [`new_antigen_constraints()`](https://immunoplex.github.io/curveRcore/reference/new_antigen_constraints.md)
  : Create Antigen-Level Constraint Settings
- [`new_calibration_result()`](https://immunoplex.github.io/curveRcore/reference/new_calibration_result.md)
  : Construct a Calibration Result Object
- [`new_calibration_result_multiplate()`](https://immunoplex.github.io/curveRcore/reference/new_calibration_result_multiplate.md)
  : Construct a Multi-Plate Calibration Result
- [`new_fit_options()`](https://immunoplex.github.io/curveRcore/reference/new_fit_options.md)
  : Create Model Fitting and Grid Options
- [`new_study_params()`](https://immunoplex.github.io/curveRcore/reference/new_study_params.md)
  : Create Study-Level Fitting Parameters
- [`resolve_effective_models()`](https://immunoplex.github.io/curveRcore/reference/resolve_effective_models.md)
  : Resolve Effective Models for a Given Configuration
- [`resolve_fixed_lower_asymptote()`](https://immunoplex.github.io/curveRcore/reference/resolve_fixed_lower_asymptote.md)
  : Resolve the Fixed Lower Asymptote Value
- [`resolve_response_col()`](https://immunoplex.github.io/curveRcore/reference/resolve_response_col.md)
  : Resolve the Response Column Name

## Calibration Result Class

The shared calibration_result S3 class.

- [`agreement_metrics()`](https://immunoplex.github.io/curveRcore/reference/agreement_metrics.md)
  : Compute Agreement Metrics Between Paired Predictions
- [`compare_calibrations()`](https://immunoplex.github.io/curveRcore/reference/compare_calibrations.md)
  : Compare Two Calibration Results (Grid Predictions)
- [`compare_parameters()`](https://immunoplex.github.io/curveRcore/reference/compare_parameters.md)
  : Compare Parameters Between Two Calibration Results
- [`compare_samples()`](https://immunoplex.github.io/curveRcore/reference/compare_samples.md)
  : Compare Sample Predictions Between Two Calibration Results
- [`new_calibration_result()`](https://immunoplex.github.io/curveRcore/reference/new_calibration_result.md)
  : Construct a Calibration Result Object
- [`new_calibration_result_multiplate()`](https://immunoplex.github.io/curveRcore/reference/new_calibration_result_multiplate.md)
  : Construct a Multi-Plate Calibration Result

## Tidy Extractors

Broom-style helpers for extracting tabular data.

- [`pcov_from_se()`](https://immunoplex.github.io/curveRcore/reference/pcov_se_conversion.md)
  [`se_from_pcov()`](https://immunoplex.github.io/curveRcore/reference/pcov_se_conversion.md)
  : Convert between posterior CV (pcov) and the log10-scale
  concentration SD
- [`tidy_grid()`](https://immunoplex.github.io/curveRcore/reference/tidy_grid.md)
  : Tidy the precision grid from a calibration result
- [`tidy_samples()`](https://immunoplex.github.io/curveRcore/reference/tidy_samples.md)
  : Tidy the per-sample predictions from a calibration result
- [`tidy_hyperparam()`](https://immunoplex.github.io/curveRcore/reference/tidy_hyperparam.md)
  : Tidy the population / noise parameters from a calibration result
- [`tidy_draws()`](https://immunoplex.github.io/curveRcore/reference/tidy_draws.md)
  : Tidy the posterior / sampling draws from a calibration result
- [`tidy_fit_diag()`](https://immunoplex.github.io/curveRcore/reference/tidy_fit_diag.md)
  : Tidy the per-fit diagnostics from a calibration result

## Precision-weight data contract

Column-level definition of the calib_weights and calib_weights_fit
tables.

- [`weights_contract()`](https://immunoplex.github.io/curveRcore/reference/weights_contract.md)
  : Data contract for the precision-weight tables
- [`validate_weights_table()`](https://immunoplex.github.io/curveRcore/reference/validate_weights_table.md)
  : Check rows against the weights contract before writing them

## Control and calibrator estimates

Column-level definition of calib_controls and the estimate columns of
calib_standards; recovery of back-calculated standards.

- [`point_estimates_contract()`](https://immunoplex.github.io/curveRcore/reference/point_estimates_contract.md)
  : Data contract for control and calibrator estimates
- [`validate_point_estimates()`](https://immunoplex.github.io/curveRcore/reference/validate_point_estimates.md)
  : Check control or standard rows against the contract before writing
  them
- [`standard_recovery()`](https://immunoplex.github.io/curveRcore/reference/standard_recovery.md)
  : Recovery and bias-aware precision of back-calculated standards
- [`add_standard_recovery_multiplate()`](https://immunoplex.github.io/curveRcore/reference/add_standard_recovery_multiplate.md)
  : Add recovery and bias-aware pcov_rmse to every curve's standard
  estimates
- [`estimate_points_from_stored()`](https://immunoplex.github.io/curveRcore/reference/estimate_points_from_stored.md)
  : Back-calculate points from a stored fit

## Release manifest

Schema version and the composite manifest of versions behind a result.

- [`calib_schema_version()`](https://immunoplex.github.io/curveRcore/reference/calib_schema_version.md)
  : Version of the calib schema defined by this package
- [`release_manifest()`](https://immunoplex.github.io/curveRcore/reference/release_manifest.md)
  : Composite release manifest
- [`manifest_json()`](https://immunoplex.github.io/curveRcore/reference/manifest_json.md)
  : Serialise a release manifest to JSON

## Data contract

The registry of the tables the data contract describes (a growing subset
of the schema), the declared grain of every table (the basis rule:
curve_id of curve_lookup is the basis of every per-fit result), the text
of the schema snapshot, a check of a database against what a program
uses, and a check of rows before they are written to the diagnostics
tables.

- [`calib_contract()`](https://immunoplex.github.io/curveRcore/reference/calib_contract.md)
  : The data contract: the tables and columns the schema promises
- [`calib_contract_tables()`](https://immunoplex.github.io/curveRcore/reference/calib_contract_tables.md)
  : The tables of the data contract
- [`calib_grain()`](https://immunoplex.github.io/curveRcore/reference/calib_grain.md)
  : The declared grain of every table: the basis rule
- [`calib_schema_sql()`](https://immunoplex.github.io/curveRcore/reference/calib_schema_sql.md)
  : The text of the installed schema snapshot
- [`check_schema()`](https://immunoplex.github.io/curveRcore/reference/check_schema.md)
  : Check a database against the contract and against what a program
  uses
- [`schema_status()`](https://immunoplex.github.io/curveRcore/reference/schema_status.md)
  : Report the schema state of a database
- [`validate_diag_table()`](https://immunoplex.github.io/curveRcore/reference/validate_diag_table.md)
  : Check rows of a diagnostics table before writing them

## Calibration schema tools

Read a database’s structure, compare it with the snapshot (the drift
test) and write the migration script that brings it to the snapshot.
These functions only read; the script they write is run with psql.

- [`schema_scope()`](https://immunoplex.github.io/curveRcore/reference/schema_scope.md)
  : The schemas the schema tools manage
- [`schema_introspect()`](https://immunoplex.github.io/curveRcore/reference/schema_introspect.md)
  : Read the structure of a database
- [`schema_fingerprint()`](https://immunoplex.github.io/curveRcore/reference/schema_fingerprint.md)
  : The structure fingerprint of a database
- [`schema_allowed_differences()`](https://immunoplex.github.io/curveRcore/reference/schema_allowed_differences.md)
  : Differences that are known, deliberate and listed, never silently
  ignored
- [`schema_drift()`](https://immunoplex.github.io/curveRcore/reference/schema_drift.md)
  : Compare a database with the snapshot (the drift test)
- [`schema_migration_sql()`](https://immunoplex.github.io/curveRcore/reference/schema_migration_sql.md)
  : Write a migration script that brings a database to the snapshot

## Eligibility & Selection

Model gating and best-model selection.

- [`assess_model_eligibility()`](https://immunoplex.github.io/curveRcore/reference/assess_model_eligibility.md)
  : Assess Model Eligibility for Quantification
- [`select_best_eligible()`](https://immunoplex.github.io/curveRcore/reference/select_best_eligible.md)
  : Select the Best Eligible Model
- [`model_n_params()`](https://immunoplex.github.io/curveRcore/reference/model_n_params.md)
  : Number of Parameters of a Calibration Model

## Detection & Quantification Limits

LOD, MDC, RDL, and shape-LOQ functions.

- [`compute_detection_limits()`](https://immunoplex.github.io/curveRcore/reference/compute_detection_limits.md)
  : Compute and attach detection limits to a calibration_result
- [`compute_detection_limits_multiplate()`](https://immunoplex.github.io/curveRcore/reference/compute_detection_limits_multiplate.md)
  : Compute detection limits for all plates in a multiplate result
- [`classify_pcov_gate()`](https://immunoplex.github.io/curveRcore/reference/classify_pcov_gate.md)
  : Classify pcov gate membership for a set of points on one curve
- [`classify_pcov_gates_multiplate()`](https://immunoplex.github.io/curveRcore/reference/classify_pcov_gates_multiplate.md)
  : Reclassify pcov_pass (grid + samples) and add pcov_gate_class
  (samples), for every curve in a fitted result, using each curve's own
  LLOQ/ULOQ
- [`classify_censoring()`](https://immunoplex.github.io/curveRcore/reference/classify_censoring.md)
  : Classify censoring for one curve's test samples
- [`classify_censoring_multiplate()`](https://immunoplex.github.io/curveRcore/reference/classify_censoring_multiplate.md)
  : Add censoring columns to every curve's test samples
- [`summarize_conc_draws()`](https://immunoplex.github.io/curveRcore/reference/summarize_conc_draws.md)
  : Summarise predictive concentration draws for test samples
- [`invert_with_bounds()`](https://immunoplex.github.io/curveRcore/reference/invert_with_bounds.md)
  : Invert a response with out-of-range responses kept as censored draws
- [`compute_shape_loq_from_grid()`](https://immunoplex.github.io/curveRcore/reference/compute_shape_loq_from_grid.md)
  : Compute curvature-based (shape) LOQs from an enriched grid
- [`enrich_grid_with_d2y()`](https://immunoplex.github.io/curveRcore/reference/enrich_grid_with_d2y.md)
  : Add a d2y_dx2 column to an existing prediction grid
- [`compute_inflection()`](https://immunoplex.github.io/curveRcore/reference/compute_inflection.md)
  : Closed-form inflection point of a calibration model

## Grid & Predictions

Prediction grid generation and curve confidence intervals.

- [`compute_curve_ci()`](https://immunoplex.github.io/curveRcore/reference/compute_curve_ci.md)
  : Compute Confidence Interval for Fitted Curve
- [`generate_prediction_grid()`](https://immunoplex.github.io/curveRcore/reference/generate_prediction_grid.md)
  : Generate a Prediction Grid of Concentrations
- [`predict_grid_response()`](https://immunoplex.github.io/curveRcore/reference/predict_grid_response.md)
  : Compute Predicted Response for a Grid

## Transforms

Data transforms applied before fitting.

- [`preprocess_standards()`](https://immunoplex.github.io/curveRcore/reference/preprocess_standards.md)
  : Full Preprocessing Pipeline for Standard Curve Data (mask-aware)
- [`perform_blank_operation()`](https://immunoplex.github.io/curveRcore/reference/perform_blank_operation.md)
  : Apply a Blank Operation to Standard Curve Data
- [`compute_concentration()`](https://immunoplex.github.io/curveRcore/reference/compute_concentration.md)
  : Compute Concentration from Dilution and Undiluted Standard
- [`compute_log_response()`](https://immunoplex.github.io/curveRcore/reference/compute_log_response.md)
  : Log10-Transform the Assay Response (mask-aware)
- [`correct_prozone()`](https://immunoplex.github.io/curveRcore/reference/correct_prozone.md)
  : Correct the Prozone (Hook) Effect

## Hook (prozone) handling

Detect the hook on each standard curve and mask the affected levels, or
apply the legacy correction.

- [`HOOK_HANDLING`](https://immunoplex.github.io/curveRcore/reference/HOOK_HANDLING.md)
  : Hook (Prozone) Handling Modes
- [`HOOK_RULE_VERSION`](https://immunoplex.github.io/curveRcore/reference/HOOK_RULE_VERSION.md)
  : Version of the Hook Masking Rule
- [`resolve_hook_handling()`](https://immunoplex.github.io/curveRcore/reference/resolve_hook_handling.md)
  : Resolve the Hook Handling Mode
- [`detect_hook()`](https://immunoplex.github.io/curveRcore/reference/detect_hook.md)
  : Detect the Hook (Prozone) on Each Standard Curve
- [`hook_mask()`](https://immunoplex.github.io/curveRcore/reference/hook_mask.md)
  : Mask the Hook Levels Found by detect_hook()
- [`apply_hook_mask()`](https://immunoplex.github.io/curveRcore/reference/apply_hook_mask.md)
  : Detect and Mask the Hook in One Step
- [`hook_noise_rows()`](https://immunoplex.github.io/curveRcore/reference/hook_noise_rows.md)
  : Rows at or Below Each Curve's Peak

## Low-end (dilute-end) spikes

Detect single calibrator wells at the dilute end that deviate from the
same wells on the other plates of the fit group; flag them or mask them.

- [`LOW_END_HANDLING`](https://immunoplex.github.io/curveRcore/reference/LOW_END_HANDLING.md)
  : Low-End Handling Modes
- [`LOW_END_RULE_VERSION`](https://immunoplex.github.io/curveRcore/reference/LOW_END_RULE_VERSION.md)
  : Version of the Low-End Rule
- [`resolve_low_end_handling()`](https://immunoplex.github.io/curveRcore/reference/resolve_low_end_handling.md)
  : Resolve the Low-End Handling Mode
- [`detect_low_end()`](https://immunoplex.github.io/curveRcore/reference/detect_low_end.md)
  : Detect Low-End Spikes and Dips in One Fit Group
- [`low_end_mask()`](https://immunoplex.github.io/curveRcore/reference/low_end_mask.md)
  : Mask the Flagged Low-End Wells
- [`apply_low_end()`](https://immunoplex.github.io/curveRcore/reference/apply_low_end.md)
  : Detect (and Optionally Mask) Low-End Wells in One Step

## Response adjustment

One blank value and one offset for values \<= 0 per fit group, shared by
standards, controls and samples.

- [`compute_response_adjustment()`](https://immunoplex.github.io/curveRcore/reference/compute_response_adjustment.md)
  : Compute the Response Adjustment for One Fit Group
- [`transform_sample_response()`](https://immunoplex.github.io/curveRcore/reference/transform_sample_response.md)
  : Put Raw Responses on the Fitting Scale
- [`untransform_response()`](https://immunoplex.github.io/curveRcore/reference/untransform_response.md)
  : Back-transform Fitted Responses to the Raw Scale

## Noise model

Constant or additive + proportional response noise, shared by both
engines.

- [`NOISE_MODELS`](https://immunoplex.github.io/curveRcore/reference/NOISE_MODELS.md)
  : Response Noise Models
- [`check_noise_model()`](https://immunoplex.github.io/curveRcore/reference/check_noise_model.md)
  : Validate a Noise Model Name
- [`noise_sd()`](https://immunoplex.github.io/curveRcore/reference/noise_sd.md)
  : Observation-Noise SD on the Fitting Scale
- [`fit_add_prop_noise()`](https://immunoplex.github.io/curveRcore/reference/fit_add_prop_noise.md)
  : Fit the Additive + Proportional Noise Parameters to Residuals

## Inverses

Back-calculation functions for all five models.

- [`inv_gompertz4()`](https://immunoplex.github.io/curveRcore/reference/inv_gompertz4.md)
  [`inv_gompertz4_fixed()`](https://immunoplex.github.io/curveRcore/reference/inv_gompertz4.md)
  : Inverse of the Gompertz Model
- [`inv_logistic4()`](https://immunoplex.github.io/curveRcore/reference/inv_logistic4.md)
  [`inv_logistic4_fixed()`](https://immunoplex.github.io/curveRcore/reference/inv_logistic4.md)
  : Inverse of the 4PL Model
- [`inv_logistic5()`](https://immunoplex.github.io/curveRcore/reference/inv_logistic5.md)
  [`inv_logistic5_fixed()`](https://immunoplex.github.io/curveRcore/reference/inv_logistic5.md)
  : Inverse of the 5PL Model
- [`inv_loglogistic4()`](https://immunoplex.github.io/curveRcore/reference/inv_loglogistic4.md)
  [`inv_loglogistic4_fixed()`](https://immunoplex.github.io/curveRcore/reference/inv_loglogistic4.md)
  : Inverse of the loglogistic4 Model
- [`inv_loglogistic5()`](https://immunoplex.github.io/curveRcore/reference/inv_loglogistic5.md)
  [`inv_loglogistic5_fixed()`](https://immunoplex.github.io/curveRcore/reference/inv_loglogistic5.md)
  : Inverse of the loglogistic5 Model

## Derivatives & Gradients

Analytical derivatives and gradient vectors.

- [`dydx_gompertz4()`](https://immunoplex.github.io/curveRcore/reference/dydx_gompertz4.md)
  : First Derivative of the Gompertz Model
- [`dydx_logistic4()`](https://immunoplex.github.io/curveRcore/reference/dydx_logistic4.md)
  : First Derivative of the 4PL Model
- [`dydx_logistic5()`](https://immunoplex.github.io/curveRcore/reference/dydx_logistic5.md)
  : First Derivative of the 5PL Model
- [`dydx_loglogistic4()`](https://immunoplex.github.io/curveRcore/reference/dydx_loglogistic4.md)
  : First Derivative of the loglogistic4 Model
- [`dydx_loglogistic5()`](https://immunoplex.github.io/curveRcore/reference/dydx_loglogistic5.md)
  : First Derivative of the loglogistic5 Model
- [`d2x_gompertz4()`](https://immunoplex.github.io/curveRcore/reference/d2x_gompertz4.md)
  : Second Derivative of the Gompertz Model
- [`d2x_logistic4()`](https://immunoplex.github.io/curveRcore/reference/d2x_logistic4.md)
  : Second Derivative of the 4PL Model
- [`d2x_logistic5()`](https://immunoplex.github.io/curveRcore/reference/d2x_logistic5.md)
  : Second Derivative of the 5PL Model (Numerical)
- [`d2x_loglogistic4()`](https://immunoplex.github.io/curveRcore/reference/d2x_loglogistic4.md)
  : Second Derivative of the loglogistic4 Model (Numerical)
- [`d2x_loglogistic5()`](https://immunoplex.github.io/curveRcore/reference/d2x_loglogistic5.md)
  : Second Derivative of the loglogistic5 Model (Numerical)
- [`grad_gompertz4()`](https://immunoplex.github.io/curveRcore/reference/grad_gompertz4.md)
  : Analytical Gradient of the Inverse Gompertz
- [`grad_logistic4()`](https://immunoplex.github.io/curveRcore/reference/grad_logistic4.md)
  : Analytical Gradient of the Inverse 4PL
- [`grad_logistic5()`](https://immunoplex.github.io/curveRcore/reference/grad_logistic5.md)
  : Analytical Gradient of the Inverse 5PL
- [`grad_loglogistic4()`](https://immunoplex.github.io/curveRcore/reference/grad_loglogistic4.md)
  : Analytical Gradient of the Inverse loglogistic4
- [`grad_loglogistic5()`](https://immunoplex.github.io/curveRcore/reference/grad_loglogistic5.md)
  : Analytical Gradient of the Inverse loglogistic5
- [`make_inv_and_grad_fixed()`](https://immunoplex.github.io/curveRcore/reference/make_inv_and_grad_fixed.md)
  : Build Inverse, Gradient, and grad_y Closures for a Model

## Posterior summaries for samples

Prior-based posterior concentration summaries (zero-probability prior,
group noise factor).

- [`posterior_group()`](https://immunoplex.github.io/curveRcore/reference/posterior_group.md)
  : Prior-based posterior summaries for one fit group

- [`posterior_grid()`](https://immunoplex.github.io/curveRcore/reference/posterior_grid.md)
  : Concentration grid for the posterior calculation

- [`posterior_curve_matrices()`](https://immunoplex.github.io/curveRcore/reference/posterior_curve_matrices.md)
  : Mean response and noise on the grid, for each curve draw

- [`posterior_likelihood()`](https://immunoplex.github.io/curveRcore/reference/posterior_likelihood.md)
  : Likelihood of each sample on the grid, averaged over curve draws

- [`posterior_fit_prior()`](https://immunoplex.github.io/curveRcore/reference/posterior_fit_prior.md)
  : Fit the group prior (and the sample noise factor) to a fit group

- [`posterior_summarize()`](https://immunoplex.github.io/curveRcore/reference/posterior_summarize.md)
  : Posterior summaries for samples on the grid

- [`posterior_columns()`](https://immunoplex.github.io/curveRcore/reference/posterior_columns.md)
  :

  Columns added to `calib_samples` by the posterior calculation

- [`posterior_default_prior()`](https://immunoplex.github.io/curveRcore/reference/posterior_default_prior.md)
  : Default prior for a group with no stored record and too few samples

- [`POSTERIOR_DEFAULT_OFFSET`](https://immunoplex.github.io/curveRcore/reference/POSTERIOR_DEFAULT_OFFSET.md)
  : Offset (log10) of the default prior location above the LLOQ

- [`POSTERIOR_DEFAULT_SD`](https://immunoplex.github.io/curveRcore/reference/POSTERIOR_DEFAULT_SD.md)
  : SD (log10) of the default prior

- [`POSTERIOR_NOISE_MAX`](https://immunoplex.github.io/curveRcore/reference/POSTERIOR_NOISE_MAX.md)
  : Upper cap of the group noise factor

- [`POSTERIOR_RULE_VERSION`](https://immunoplex.github.io/curveRcore/reference/POSTERIOR_RULE_VERSION.md)
  : Version of the prior-based posterior rule

## Example data sets

Data from immune assays

- [`bead_assay_example`](https://immunoplex.github.io/curveRcore/reference/bead_assay_example.md)
  : Bead-based immunoassay example dataset
- [`elisa_assay_example`](https://immunoplex.github.io/curveRcore/reference/elisa_assay_example.md)
  : ELISA example dataset

## Utilities

Internal helpers and shared utilities.

- [`filter_by_curve_id()`](https://immunoplex.github.io/curveRcore/reference/filter_by_curve_id.md)
  : Filter a Dataset List by Curve ID
- [`safe_unique()`](https://immunoplex.github.io/curveRcore/reference/safe_unique.md)
  : Safe unique with NA handling
- [`geom_mean()`](https://immunoplex.github.io/curveRcore/reference/geom_mean.md)
  : Geometric mean
- [`.extract_param_ci()`](https://immunoplex.github.io/curveRcore/reference/dot-extract_param_ci.md)
  : Extract parameter CIs from an ensemble entry
- [`.fmt_na()`](https://immunoplex.github.io/curveRcore/reference/dot-fmt_na.md)
  : Format a number for messages, NA-safe
- [`.interp_response()`](https://immunoplex.github.io/curveRcore/reference/dot-interp_response.md)
  : Linear interpolation of predicted_response at a log10 concentration
- [`.parabolic_refine()`](https://immunoplex.github.io/curveRcore/reference/dot-parabolic_refine.md)
  : 3-point parabolic interpolation for a set of extremum indices
- [`.safe_invert_model()`](https://immunoplex.github.io/curveRcore/reference/dot-safe_invert_model.md)
  : Safely invert a named model at a response value
- [`.safe_pow10()`](https://immunoplex.github.io/curveRcore/reference/dot-safe_pow10.md)
  : Safe 10^x, NA-propagating
