/**
 * Phase 2 (site) — fit Ridge on the given feature set.
 *
 * Runs `oadr-cpep fit-ridge` over this site's own data on the feature list handed
 * in (chained from select_features_process, or an external feature list). Data files are
 * passed EXPLICITLY (`data_args`) and staged flat. Emits the coefficient vector (to
 * the aggregator), the 5-fold CV metrics, and a fit graphic, stamped `from-<src>`.
 *
 * `data_args` carries ONE input source, built in main.nf: either the explicit
 * data-file flags, or the Cohort Browser flags (`--cohort-id --cohort-sql-file
 * [--cohort-target-sql-file|--cpeptide]`), with the .sql files staged flat like
 * any other input. Credentials come from the task environment, never from an
 * argument: they arrive as a staged file (`cb_env`) that the script sources.
 *
 * Input : val site, path features, val data_args, path data_files (staged)
 * Output: vector -> *_ridge_vector.csv ; metrics ; figures ;
 *         payload -> *_ridge_iter<n>.json (only with --emit_json) ;
 *         predictions -> *_ridge_fit_predictions.csv (stays at the site)
 */
process fit_ridge_process {
    tag "fit_ridge_${site}"
    label 'oadr_cpep'
    containerOptions '--entrypoint ""'
    publishDir "${params.outdir}", mode: params.publish_mode

    input:
    val site
    path features
    val data_args
    path data_files
    path init_vector
    path cb_env   // Cohort Browser credentials to source, or the empty NO_CB_ENV stand-in

    output:
    path "*_ridge_vector.csv",         emit: vector
    path "*_ridge_fit_metrics.csv",    emit: metrics
    path "*_ridge_fit.{png,svg,html}", emit: figures
    // Per-subject held-out and in-sample predictions, for `oadr-cpep round-metrics`
    // to compare this round with the previous one as a PAIRED difference. Subject-
    // level: it stays at the site, and must never be mapped as a Federated Data
    // Output. The exchange format is the *_iter<n>.json payload above.
    path "*_ridge_fit_predictions.csv", emit: predictions
    // the JSON exchange payload — coefficients keyed by concept id, and for
    // the RF the trees as data. Written only with --emit_json, hence optional.
    path "*_ridge_iter*.json",          emit: payload, optional: true

    script:
    """
    . ./${cb_env}
    oadr-cpep fit-ridge \
        --site ${site} \
        --panel ${params.panel} \
        --features ${features} \
        ${data_args} \
        ${init_vector.name == 'NO_INIT_VECTOR' ? '' : "--init-vector ${init_vector.name}"} \
        --alpha ${params.ridge_alpha} \
        --n-boot ${params.n_boot} \
        --iteration ${params.iteration} \
        --seed ${params.seed} ${params.emit_json ? '--emit-json' : ''}
    """
}
