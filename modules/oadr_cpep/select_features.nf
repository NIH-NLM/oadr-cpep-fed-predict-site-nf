/**
 * Phase 1 (site) — LASSO feature selection.
 *
 * Runs `oadr-cpep select-features` on this institution's own data. The data files
 * are passed EXPLICITLY (`data_args` = the `--aa/--demo/--cpeptide/…` flags built in
 * main.nf) and staged flat (`data_files`). Emits the selected-features list (which
 * feeds the fits via a channel, and the aggregator) and the full LASSO result;
 * no subject-level data leaves the site.
 *
 * `data_args` carries ONE input source, built in main.nf: either the explicit
 * data-file flags, or the Cohort Browser flags (`--cohort-id --cohort-sql-file
 * [--cohort-target-sql-file|--cpeptide]`), with the .sql files staged flat like
 * any other input. Credentials come from the task environment, never from an
 * argument: they arrive as a staged file (`cb_env`) that the script sources.
 *
 * Input : val site, val data_args (the input flags), path data_files (staged)
 * Output: selected -> *_selected_features.csv ; full -> *_lasso_selection.csv
 */
process select_features_process {
    tag "select_features_${site}"
    label 'oadr_cpep'
    containerOptions '--entrypoint ""'
    publishDir "${params.outdir}", mode: params.publish_mode

    input:
    val site
    val data_args
    path data_files
    path cb_env   // Cohort Browser credentials to source, or the empty NO_CB_ENV stand-in

    output:
    path "*_selected_features.csv", emit: selected
    path "*_lasso_selection.csv",   emit: full

    script:
    """
    . ./${cb_env}
    oadr-cpep select-features \
        --site ${site} \
        --panel ${params.panel} \
        ${data_args} \
        --seed ${params.seed}
    """
}
