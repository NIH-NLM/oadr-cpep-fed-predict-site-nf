/**
 * Phase 2 (site) — fit LASSO on the given feature set.
 *
 * Runs `oadr-cpep fit-lasso` over this site's own data on the feature list handed
 * in. Data files are passed EXPLICITLY (`data_args`) and staged flat. Emits the
 * coefficient vector (to the aggregator), the 5-fold CV metrics, and a fit graphic,
 * stamped `from-<src>`.
 *
 * `data_args` carries ONE input source, built in main.nf: either the explicit
 * data-file flags, or the Cohort Browser flags (`--cohort-id --cohort-sql-file
 * [--cohort-target-sql-file|--cpeptide]`), with the .sql files staged flat like
 * any other input. Credentials come from the task environment, never from an
 * argument: they arrive as a staged file (`cb_env`) that the script sources.
 *
 * Input : val site, path features, val data_args, path data_files (staged)
 * Output: vector -> *_lasso_vector.csv ; metrics ; figures ;
 *         payload -> *_lasso_iter<n>.json (only with --emit_json) ;
 *         predictions -> *_lasso_fit_predictions.csv (stays at the site)
 */
process fit_lasso_process {
    tag "fit_lasso_${site}"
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
    path "*_lasso_vector.csv",         emit: vector
    path "*_lasso_fit_metrics.csv",    emit: metrics
    path "*_lasso_fit.{png,svg,html}", emit: figures
    // Per-subject held-out and in-sample predictions, for `oadr-cpep round-metrics`
    // to compare this round with the previous one as a PAIRED difference. Subject-
    // level: it stays at the site, and must never be mapped as a Federated Data
    // Output. The exchange format is the *_iter<n>.json payload above.
    path "*_lasso_fit_predictions.csv", emit: predictions
    // the JSON exchange payload — coefficients keyed by concept id, and for
    // the RF the trees as data. Written only with --emit_json, hence optional.
    path "*_lasso_iter*.json",          emit: payload, optional: true

    script:
    """
    . ./${cb_env}
    oadr-cpep fit-lasso \
        --site ${site} \
        --panel ${params.panel} \
        --features ${features} \
        ${data_args} \
        ${init_vector.name == 'NO_INIT_VECTOR' ? '' : "--init-vector ${init_vector.name}"} \
        --alpha ${params.lasso_alpha} \
        --n-boot ${params.n_boot} \
        --iteration ${params.iteration} \
        --seed ${params.seed} ${params.emit_json ? '--emit-json' : ''}
    """
}
