-- =============================================================================
-- 30_seed_settings.sql -- the settings catalog and the system-wide defaults.
--   calib_settings_meta       one row per setting: group, label, type, control,
--                             choices, description (drives the Settings UI)
--   calib_settings (project_id = -1)
--                             the __system__ tier of the settings cascade: the
--                             value used when no project/study/experiment/
--                             feature/antigen row overrides it
-- GENERATED from the production database (catalog and system tier only; no
-- project data). Re-running is safe: existing rows are left as they are.
-- =============================================================================
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('standard_dilution_reference', 'assay_import', 'Standard curve dilution reference (label -> dilution, JSON)', 'character', 'textInput', NULL, NULL, 'Usually set automatically during import (Standards dilution reference step); edit here directly only to add or correct a value for the whole study without re-importing.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('failed_well_criteria', 'bead_count', 'Failed Well Criteria', 'character', 'radioButtons', 'Below_Upper_Threshold,Below_Lower_Threshold', 35, 'Rule that marks a well failed (below upper vs. below lower threshold).') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('lower_bc_threshold', 'bead_count', 'Lower Threshold', 'numeric', 'numericInput', 'NA,Inf', 9, 'Minimum bead count for a well to be usable.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('pct_agg_threshold', 'bead_count', 'Aggregate Beads Threshold', 'numeric', 'numericInput', 'NA,Inf', 9, 'Maximum percent aggregate beads before a well is flagged.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('upper_bc_threshold', 'bead_count', 'Upper Threshold', 'numeric', 'numericInput', 'NA,Inf', 9, 'Bead count above which a well is flagged.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('adapt_delta', 'calibration', 'Bayesian sampler target acceptance (adapt_delta)', 'numeric', 'numericInput', NULL, NULL, 'Bayesian only: NUTS target acceptance (0-1). Raise toward 0.95-0.99 if a fit reports divergences.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('apply_prozone', 'calibration', 'Apply prozone correction', 'boolean', 'switchInput', 'TRUE,FALSE', NULL, 'Apply the high-dose hook (prozone) correction when a curve hooks at high concentration.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('bayes_chains', 'calibration', 'Bayesian chains', 'integer', 'numericInput', NULL, NULL, 'Bayesian only: number of MCMC chains.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('bayes_sampling', 'calibration', 'Bayesian post-warmup draws/chain', 'integer', 'numericInput', NULL, NULL, 'Bayesian only: post-warmup draws per chain. Higher = smoother posteriors, slower fits.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('bayes_single_plate', 'calibration', 'Bayesian single-plate (unpooled) fit', 'boolean', 'switchInput', NULL, NULL, 'Bayesian only. If TRUE, each plate is fit independently (N_plates = 1, no cross-plate pooling) instead of one multiplate hierarchy. Default FALSE (multiplate pooling). The frequentist engine is always per-plate and ignores this flag.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('bayes_warmup', 'calibration', 'Bayesian warmup iterations', 'integer', 'numericInput', NULL, NULL, 'Bayesian only: warmup (burn-in) iterations per chain.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('blank_option', 'calibration', 'Blank control handling', 'character', 'radioButtons', 'ignored,included,subtracted,subtracted_3x,subtracted_10x', NULL, 'How blank/background wells are handled (ignored, included, or subtracted at a multiple).') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('decision_cutoff', 'calibration', 'Decision cutoff (concentration)', 'numeric', 'numericInput', NULL, NULL, 'Optional concentration threshold, in the same dilution-corrected units as final_concentration (e.g. a protective level). Each sample then gets p_below_cutoff, the probability its concentration is below it. Leave unset for none. Usually set per antigen.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('include_measurement_error', 'calibration', 'Include assay measurement error', 'boolean', 'switchInput', 'TRUE,FALSE', NULL, 'Bayesian only: propagate assay measurement error into the posterior (false = curve-only precision).') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('is_log_independent', 'calibration', 'Log-transform concentration axis', 'boolean', 'switchInput', 'TRUE,FALSE', NULL, 'Fit on a log-transformed concentration axis.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('is_log_response', 'calibration', 'Log-transform response axis', 'boolean', 'switchInput', 'TRUE,FALSE', NULL, 'Fit on a log-transformed response (MFI) axis.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('l_asy_constraint_method', 'calibration', 'Lower-asymptote constraint method', 'character', 'radioButtons', 'default', NULL, 'Lower-asymptote constraint method (legacy).') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('l_asy_max_constraint', 'calibration', 'Lower-asymptote max constraint', 'numeric', 'numericInput', NULL, NULL, 'Lower-asymptote upper bound (legacy; active only under a non-default constraint method).') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('l_asy_min_constraint', 'calibration', 'Lower-asymptote min constraint', 'numeric', 'numericInput', NULL, NULL, 'Lower-asymptote lower bound (legacy; active only under a non-default constraint method).') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('model_form_list', 'calibration', 'Models to fit', 'character', 'selectInput,multiple', 'logistic4,loglogistic4,gompertz4,logistic5,loglogistic5', NULL, 'Which curve models are fit and compared (each scored independently; order is cosmetic).') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('n_interval_draws', 'calibration', 'Interval draws (frequentist)', 'integer', 'numericInput', NULL, NULL, 'Monte Carlo draws per sample for frequentist predictive intervals and threshold probabilities. Default 1000; 0 disables them. Bayesian fits use their posterior draws instead.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('noise_model', 'calibration', 'Response noise model', 'character', 'radioButtons', 'constant,add_prop', NULL, 'How the spread of the standards around the curve is modelled. constant (default): one SD on the fitting scale. add_prop: an additive floor plus a part proportional to the response, sqrt(sigma_add^2 + (cv * mean)^2), estimated once per fit group. Use add_prop for absorbance (ELISA OD), where a constant SD over-trusts either the low end (log response) or the high end (linear response).') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('hook_handling', 'calibration', 'Hook (prozone) handling', 'character', 'radioButtons', 'none,correct,mask', NULL, 'What to do when the signal falls again at the highest standard concentrations (hook or prozone effect). mask (default): find the standard levels that fall clearly below the peak and leave them out of the fit. correct: the older prozone correction, which replaces points past the peak with rising values (kept so earlier results reproduce). none: use every standard as measured. Manual masks are always kept.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('hook_mask_sd', 'calibration', 'Hook detection threshold (noise SDs)', 'numeric', 'numericInput', '0.5,5', NULL, 'With hook handling = mask: how far below the peak, in noise standard deviations, a more concentrated standard level must fall to count as hooked. Default 1. Higher values mask only deeper hooks.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('hook_mask_max_levels', 'calibration', 'Hook masking cap (levels)', 'integer', 'numericInput', '0,10', NULL, 'With hook handling = mask: the most standard levels masked on one curve. Default 0 = no cap (mask every hooked level). The rule never masks the peak and always keeps enough levels to fit the largest model.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('pcov_threshold', 'calibration', 'Precision budget (%CV)', 'numeric', 'numericInput', NULL, NULL, 'Replicate precision gate, as a %CV. Standard-curve points whose replicate %CV exceeds this value are excluded from the fit. The settings migration reset every study to a single global default of 20. Raising it admits noisier standards (more points kept, looser fit); lowering it is stricter (fewer points kept). Change this only for a specific study/experiment/feature/antigen where the default gate is demonstrably wrong for that assay.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('persist_draws', 'calibration', 'Persist posterior/sampling draws', 'boolean', 'switchInput', NULL, NULL, 'If TRUE, the fitting engine writes the full posterior (Bayesian) or asymptotic-MVN (frequentist) parameter draws to calib_draws. Heavy output; default FALSE. Does not gate calib_hyperparam / calib_fit_diag.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('standard_curve_concentration', 'calibration', 'Top standard concentration', 'numeric', 'numericInput', NULL, NULL, 'Top standard concentration for this antigen, in the reported unit. Antigen-intrinsic; set per antigen.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('is_binary_gc', 'dilution_analysis', 'Use Passing Limit of Detection as binary', 'boolean', 'checkbox', 'TRUE,FALSE', 9, 'Treat the passing limit-of-detection gate as a binary pass/fail.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('node_order', 'dilution_analysis', 'Type of Sample Limit', 'character', 'selectInput, multiple', 'limits_of_detection,limits_of_quantification,linear_region', 20, 'Which limit type bounds a sample (limits of detection vs. limits of quantification).') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('one_pass_acceptable_Tx', 'dilution_analysis', 'One Passing Dilution AU Treatment:', 'character', 'radioButtons', 'all_au,passing_au,geom_all_au,geom_passing_au,replace_blank,exclude_au', 20, 'AU treatment when exactly one dilution passes.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('two_plus_pass_acceptable_Tx', 'dilution_analysis', 'Two or More Passing Dilution AU Treatment:', 'character', 'radioButtons', 'all_au,passing_au,geom_all_au,geom_passing_au,replace_blank,exclude_au', 20, 'AU treatment when two or more dilutions pass.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('valid_gate_class', 'dilution_analysis', 'Passing Limit of Detection', 'character', 'selectInput', 'Between_Limits_of_Detection,Above_Upper_Limit_of_Detection,Below_Lower_Limit_of_Detection', 20, 'Which gate classification counts as a passing/valid measurement.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('zero_pass_concentrated_diluted_Tx', 'dilution_analysis', 'Zero Passing Dilutions Too Concentrated and Too Diluted AU Treatment:', 'character', 'radioButtons', 'all_au,passing_au,geom_all_au,geom_passing_au,replace_blank,exclude_au', 20, 'AU treatment when zero dilutions pass and the sample is both too concentrated and too diluted.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('zero_pass_concentrated_Tx', 'dilution_analysis', 'Zero Passing Dilutions Too Concentrated AU Treatment:', 'character', 'radioButtons', 'all_au,passing_au,geom_all_au,geom_passing_au,replace_blank,exclude_au', 20, 'AU treatment when zero dilutions pass and the sample is too concentrated.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('zero_pass_diluted_Tx', 'dilution_analysis', 'Zero Passing Dilutions Too Diluted AU Treatment:', 'character', 'radioButtons', 'all_au,passing_au,geom_all_au,geom_passing_au,replace_blank,exclude_au', 20, 'AU treatment when zero dilutions pass and the sample is too diluted.') ON CONFLICT (param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings_meta (param_name, param_group, param_label, param_data_type, param_control_type, param_choices_list, param_char_len, param_description) VALUES ('compute_cluster', 'infrastructure', 'Compute cluster (i-spi-compute clone routing label)', 'character', 'textInput', NULL, NULL, 'Which deployed i-spi-compute clone this project/study submits fit jobs to. Leave unset to use the default clone. Must match a clone label the app is configured with (ISPI_COMPUTE_URL__<LABEL> env var on the app pod) -- an unrecognized label silently falls back to the default clone.') ON CONFLICT (param_name) DO NOTHING;

INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'failed_well_criteria', 'character', NULL, NULL, NULL, 'Below_Lower_Threshold', 'bead_count', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'lower_bc_threshold', 'numeric', NULL, 35, NULL, NULL, 'bead_count', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'pct_agg_threshold', 'numeric', NULL, 30, NULL, NULL, 'bead_count', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'upper_bc_threshold', 'numeric', NULL, 50, NULL, NULL, 'bead_count', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'adapt_delta', 'numeric', NULL, 0.9, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'apply_prozone', 'boolean', NULL, NULL, true, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'bayes_chains', 'integer', 4, NULL, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'bayes_sampling', 'integer', 1500, NULL, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'bayes_single_plate', 'boolean', NULL, NULL, false, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'bayes_warmup', 'integer', 1000, NULL, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'blank_option', 'character', NULL, NULL, NULL, 'ignored', 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'include_measurement_error', 'boolean', NULL, NULL, true, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'is_log_independent', 'boolean', NULL, NULL, true, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'is_log_response', 'boolean', NULL, NULL, true, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'l_asy_constraint_method', 'character', NULL, NULL, NULL, 'default', 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'l_asy_max_constraint', 'numeric', NULL, 0, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'l_asy_min_constraint', 'numeric', NULL, 0, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'model_form_list', 'character', NULL, NULL, NULL, 'logistic4,loglogistic4,gompertz4,logistic5,loglogistic5', 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'noise_model', 'character', NULL, NULL, NULL, 'constant', 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'hook_handling', 'character', NULL, NULL, NULL, 'mask', 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'hook_mask_sd', 'numeric', NULL, 1.0, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'hook_mask_max_levels', 'integer', 0, NULL, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'pcov_threshold', 'numeric', NULL, 20, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'persist_draws', 'boolean', NULL, NULL, false, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'standard_curve_concentration', 'numeric', NULL, 10000, NULL, NULL, 'calibration', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'is_binary_gc', 'boolean', NULL, NULL, false, NULL, 'dilution_analysis', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'node_order', 'character', NULL, NULL, NULL, 'limits_of_quantification', 'dilution_analysis', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'one_pass_acceptable_Tx', 'character', NULL, NULL, NULL, 'geom_passing_au', 'dilution_analysis', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'two_plus_pass_acceptable_Tx', 'character', NULL, NULL, NULL, 'geom_passing_au', 'dilution_analysis', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'valid_gate_class', 'character', NULL, NULL, NULL, 'Between_Limits_of_Detection', 'dilution_analysis', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'zero_pass_concentrated_diluted_Tx', 'character', NULL, NULL, NULL, 'all_au', 'dilution_analysis', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'zero_pass_concentrated_Tx', 'character', NULL, NULL, NULL, 'all_au', 'dilution_analysis', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'zero_pass_diluted_Tx', 'character', NULL, NULL, NULL, 'all_au', 'dilution_analysis', 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;
INSERT INTO madi_results.calib_settings (project_id, param_name, param_data_type, param_integer_value, param_numeric_value, param_boolean_value, param_character_value, param_group, param_user) VALUES (-1, 'n_interval_draws', 'integer', 1000, NULL, NULL, NULL, NULL, 'i-spi-deployment seed') ON CONFLICT (project_id, study_accession, experiment_accession, feature, antigen, param_name) DO NOTHING;

-- =============================================================================
-- Settings added after the production extract above: the low-end calibrator rule (7),
-- the Bayesian group-scale rule (2) and the prior-based sample estimates (3). The rows are
-- the data statements of curveRcore migrations 015, 016 and 017, copied unchanged from
-- curveRcore inst/sql/history (the generated migration changes structure only, so a
-- database that is brought to the new schema gets these rows by running this file).
-- Re-running is safe: existing rows are left as they are.
-- =============================================================================
-- from curveRcore inst/sql/history/015_low_end_handling_setting.sql
INSERT INTO madi_results.calib_settings
  (project_id, study_accession, experiment_accession, feature, antigen,
   param_name, param_data_type, param_integer_value, param_numeric_value,
   param_boolean_value, param_character_value, param_group, param_user)
VALUES
  (-1,'__none__','__none__','__none__','__none__','low_end_handling','character',
   NULL,NULL,NULL,'flag','calibration','__seed__'),
  (-1,'__none__','__none__','__none__','__none__','low_end_sd','numeric',
   NULL,4.0,NULL,NULL,'calibration','__seed__'),
  (-1,'__none__','__none__','__none__','__none__','low_end_min_sd','numeric',
   NULL,0.03,NULL,NULL,'calibration','__seed__'),
  (-1,'__none__','__none__','__none__','__none__','low_end_levels','integer',
   3,NULL,NULL,NULL,'calibration','__seed__'),
  (-1,'__none__','__none__','__none__','__none__','low_end_sides','character',
   NULL,NULL,NULL,'both','calibration','__seed__'),
  (-1,'__none__','__none__','__none__','__none__','low_end_max_per_curve','integer',
   2,NULL,NULL,NULL,'calibration','__seed__'),
  (-1,'__none__','__none__','__none__','__none__','low_end_min_plates','integer',
   6,NULL,NULL,NULL,'calibration','__seed__')
ON CONFLICT ON CONSTRAINT calib_settings_scope_param_uniq DO NOTHING;

INSERT INTO madi_results.calib_settings_meta
  (param_name, param_group, param_label, param_data_type,
   param_control_type, param_choices_list, param_description)
VALUES
  ('low_end_handling', 'calibration', 'Low-end calibrator outliers', 'character',
   'radioButtons', 'none,flag,mask',
   'Single calibrator wells at the most dilute levels that sit far from the same '
   || 'wells on the other plates of the same fit group (a spike or a dip). flag '
   || '(default): find them and mark them in Explore fits, change nothing in the '
   || 'fit. mask: also leave them out of the fit. none: do not look. Manual masks '
   || 'are always kept.'),
  ('low_end_sd', 'calibration', 'Low-end threshold (robust SDs)', 'numeric',
   'numericInput', '2,10',
   'How far a dilute-end calibrator must sit from its expected value, in robust '
   || 'standard deviations, to be flagged. Default 4 (about 1 chance flag per '
   || '12,000 wells). 3 flags about twice as many curves, mostly mild deviations.'),
  ('low_end_min_sd', 'calibration', 'Low-end minimum SD (log10)', 'numeric',
   'numericInput', '0,1',
   'Smallest standard deviation used for the low-end rule, in log10 units. '
   || 'Default 0.03. Stops a group of unusually tight plates from flagging tiny '
   || 'differences.'),
  ('low_end_levels', 'calibration', 'Low-end levels examined', 'integer',
   'numericInput', '3,6',
   'How many of the most dilute calibrator levels are examined. Default 3.'),
  ('low_end_sides', 'calibration', 'Low-end sides', 'character',
   'radioButtons', 'both,high,low',
   'both (default): flag spikes (too high) and dips (too low). high or low: one '
   || 'direction only.'),
  ('low_end_max_per_curve', 'calibration', 'Low-end cap (wells per curve)', 'integer',
   'numericInput', '0,10',
   'Most dilute-end wells flagged on one curve, largest deviation first. Default '
   || '2; 0 = no cap. The rule always keeps enough levels to fit the largest model.'),
  ('low_end_min_plates', 'calibration', 'Low-end minimum plates', 'integer',
   'numericInput', '3,50',
   'Plates a fit group needs for the cross-plate rule. Default 6. Smaller groups '
   || 'use a stricter within-curve check that finds fewer outliers.')
ON CONFLICT (param_name) DO NOTHING;

-- from curveRcore inst/sql/history/016_group_scale_rule_setting.sql
INSERT INTO madi_results.calib_settings
  (project_id, study_accession, experiment_accession, feature, antigen,
   param_name, param_data_type, param_integer_value, param_numeric_value,
   param_boolean_value, param_character_value, param_group, param_user)
VALUES
  (-1,'__none__','__none__','__none__','__none__','group_scale_rule','character',
   NULL,NULL,NULL,'none','calibration','__seed__'),
  (-1,'__none__','__none__','__none__','__none__','group_scale_max_plates','integer',
   5,NULL,NULL,NULL,'calibration','__seed__')
ON CONFLICT ON CONSTRAINT calib_settings_scope_param_uniq DO NOTHING;

INSERT INTO madi_results.calib_settings_meta
  (param_name, param_group, param_label, param_data_type,
   param_control_type, param_choices_list, param_description)
VALUES
  ('group_scale_rule', 'calibration', 'Bayesian group-scale rule', 'character',
   'radioButtons', 'none,plate_count',
   'How the Bayesian hierarchy treats the plate-to-plate spread of the curve '
   || 'parameters in small fit groups. none (default): the standard model for '
   || 'every group. plate_count: a single plate gets a model without the '
   || 'plate-to-plate spread (it cannot be estimated from one plate), groups of '
   || '2 to 5 plates get a tighter prior on it, larger groups the standard model. '
   || 'Removes the divergent transitions of small groups; estimates and interval '
   || 'coverage were unchanged in simulation. Bayesian engine only.'),
  ('group_scale_max_plates', 'calibration', 'Group-scale rule: largest group', 'integer',
   'numericInput', '2,50',
   'Largest fit group (plates) that still gets the tighter plate-to-plate prior '
   || 'when the rule is plate_count. Default 5.')
ON CONFLICT (param_name) DO NOTHING;

-- from curveRcore inst/sql/history/017_posterior_estimates.sql
INSERT INTO madi_results.calib_settings
  (project_id, study_accession, experiment_accession, feature, antigen,
   param_name, param_data_type, param_integer_value, param_numeric_value,
   param_boolean_value, param_character_value, param_group, param_user)
VALUES
  (-1,'__none__','__none__','__none__','__none__','posterior_estimates','character',
   NULL,NULL,NULL,'none','calibration','__seed__'),
  (-1,'__none__','__none__','__none__','__none__','posterior_zero_prob','numeric',
   NULL,0.05,NULL,NULL,'calibration','__seed__'),
  (-1,'__none__','__none__','__none__','__none__','posterior_min_samples','integer',
   20,NULL,NULL,NULL,'calibration','__seed__')
ON CONFLICT ON CONSTRAINT calib_settings_scope_param_uniq DO NOTHING;

INSERT INTO madi_results.calib_settings_meta
  (param_name, param_group, param_label, param_data_type,
   param_control_type, param_choices_list, param_description)
VALUES
  ('posterior_estimates', 'calibration', 'Prior-based estimates below the LLOQ', 'character',
   'radioButtons', 'none,on',
   'Adds, beside the existing estimates, an interval and a probability for every '
   || 'sample under a stated prior: most samples are likely to be small or zero, '
   || 'and this is used to say what a reading near or below the LLOQ means. none '
   || '(default): the existing columns only. on: the Bayesian engine also writes '
   || 'post_mean, post_q_lo, post_q_med, post_q_hi, post_p_below_lloq and the prior '
   || 'used (prior_source: fitted on this group, stored, default or none). Bayesian '
   || 'engine only; it does not change the existing columns.'),
  ('posterior_zero_prob', 'calibration', 'Prior probability of exactly zero', 'numeric',
   'numericInput', '0,0.5',
   'Probability that a sample has exactly zero analyte in the prior used for the '
   || 'prior-based estimates. Default 0.05. It is fixed and not fitted, because '
   || 'fitting it was unreliable in simulation.'),
  ('posterior_min_samples', 'calibration', 'Fewest samples to fit a prior', 'integer',
   'numericInput', '5,500',
   'A fit group with at least this many samples fits its own prior. A smaller group '
   || 'uses a stored prior from larger runs if one exists, and otherwise the wide '
   || 'default prior (prior_source = default). Default 20.')
ON CONFLICT (param_name) DO NOTHING;
