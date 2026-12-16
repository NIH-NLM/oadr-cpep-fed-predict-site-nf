#!/usr/bin/env nextflow
/*
========================================================================================
  oadr-cpep-fed-predict-site-nf  —  the per-site (institution) workflow
========================================================================================
  A single DAG: select_features_process ──▶ fit_ridge_process / fit_lasso_process / fit_rf_process, with the selected
  features fed to the fits through a channel (the sc-nsforest chaining model).

  TWO INPUT SOURCES, mutually exclusive, identical downstream:

    files   (local / off-platform)  the study's data files for the panel
            Panel A: --tidy --cpeptide ; Panel B: --aa --demo --cpeptide [--arms --arm_subjects]
            No directory, no glob, nothing resolved by name.

    cohort  (on the Lifebit platform)  a CloudOS Cohort Browser selection
            --cohort_id <id> --cohort_sql <q.sql> [--cohort_target_sql <t.sql> | --cpeptide <csv>]
            The cohort serves OMOP, so the queries select concept ids and the
            concept id is what travels into the coefficient payloads — which is
            how two sites combine the same clinical entity without agreeing on
            column names. Run `oadr-cpep describe-cohort --cohort-id <id>` first
            to see the cohort's tables and columns; there is no list-cohorts call
            and no way to discover a cohort's shape offline.
            Credentials are read from the task environment (see nextflow.config),
            never from a parameter or a command line.

  Two alternate entries at the federation boundaries:
    --features <csv>            fit on an external feature list (e.g. the aggregator's
                                consensus) instead of chaining from this site's select.
    --federated_ridge/_lasso/_rf  apply the aggregator's federated vectors to this site
                                (solo vs federated) — runs APPLY instead of select/fit.

  Every step runs the shared ghcr.io/nih-nlm/oadr-cpep container. Only model
  parameters and scalar performance summaries ever leave the site.
*/

nextflow.enable.dsl = 2

include { select_features_process }    from './modules/oadr_cpep/select_features.nf'
include { fit_ridge_process }          from './modules/oadr_cpep/fit_ridge.nf'
include { fit_lasso_process }          from './modules/oadr_cpep/fit_lasso.nf'
include { fit_rf_process }             from './modules/oadr_cpep/fit_rf.nf'
include { apply_coefficients_process } from './modules/oadr_cpep/apply_coefficients.nf'

// The arm's label in the shared outputs. Standalone that is --site. On the platform
// the federated orchestrator hands every arm one shared parameter table and varies
// only the cohort, so --site cannot differ between arms and the injected cohort_id is
// the fallback. The result is stamped into every output filename, and those filenames
// are what the platform's Federated Data Outputs globs match on, so it is made
// filename-safe here rather than trusted to be.
def arm_label() {
    def raw = (params.site ?: params.site_id ?: params.cohort_id)?.toString()?.trim()
    if (!raw)
        error "Please provide --site (the study id, e.g. SDY524) — or --cohort_id, whose value then labels this arm's outputs."
    return raw.replaceAll(/[^A-Za-z0-9._-]/, '_')
}

// A value the platform did not substitute still reads {{name}}. Caught here it costs a
// second; caught where it is used it costs every container pull first — and an unfilled
// {{cohort_id}} would not fail at all, it would read the wrong arm's data under the
// right arm's label.
def reject_placeholders() {
    ['apikey', 'workspace_id', 'cohort_id', 'schema', 'db_name', 'base_url', 'site_id'].each { k ->
        def v = params[k]
        if (v && v.toString().trim().startsWith('{{'))
            error "${k} is still a placeholder (text in {{ }}): the platform did not fill it in. " +
                  (k == 'apikey'
                     ? "Leave apikey out of any params file you write by hand and export CLOUDOS_API_KEY instead."
                     : "Check the federated orchestrator's parameter table for ${k}.")
    }
}

// Names only, never values. A platform that injects a secret into the job
// environment does so under a name of its own choosing, and the only way to learn
// that name is to look. Printing the names is safe; printing the values would put a
// live key into the run log, where it would outlive the run.
def report_env_names() {
    def names = System.getenv().keySet().sort()
    log.info "environment variables visible to the head job (${names.size()}), names only:"
    names.collate(4).each { row -> log.info "    " + row.join('  ') }
}

// Cohort Browser settings for the tasks. An exported variable wins over the parameter.
def cohort_browser_vars() {
    return [
        CLOUDOS_API_KEY     : System.getenv('CLOUDOS_API_KEY')      ?: params.apikey,
        CLOUDOS_WORKSPACE_ID: System.getenv('CLOUDOS_WORKSPACE_ID') ?: params.workspace_id ?: params.cloudos_workspace_id,
        CLOUDOS_BASE_URL    : System.getenv('CLOUDOS_BASE_URL')     ?: params.cloudos_base_url ?: params.base_url
    ].findAll { _k, v -> v }
}

workflow {
    if (params.debug_env) report_env_names()
    reject_placeholders()
    def site = arm_label()

    // One input source or the other. Both produce the same two things — a CLI-arg
    // string referencing staged basenames, and the bundle of files to stage — so
    // every process below is unchanged by the choice.
    def cohort_mode = params.cohort_id as boolean
    def cb_vars     = cohort_browser_vars()
    def da     = []
    def inputs = []

    if (cohort_mode) {
        def also_files = [params.tidy, params.aa, params.demo,
                          params.arms, params.arm_subjects].findAll { f -> f }
        if (also_files)
            error "--cohort_id reads the cohort itself; do not also pass --tidy/--aa/--demo/--arms/--arm_subjects. (--cpeptide may accompany it, as a local target.)"
        if (!params.cohort_sql)
            error "Please provide --cohort_sql: a .sql file selecting person_id, measurement_concept_id and value_as_number. Run `oadr-cpep describe-cohort --cohort-id ${params.cohort_id}` to see the cohort's tables and columns."
        if (!params.cohort_target_sql && !params.cpeptide)
            error "Please provide --cohort_target_sql (the outcome query) or --cpeptide (a local target file) — a cohort export does not necessarily carry the outcome."

        da << "--cohort-id ${params.cohort_id}"
        da << "--cohort-sql-file ${file(params.cohort_sql).name}"
        inputs << params.cohort_sql
        if (params.cohort_target_sql) {
            da << "--cohort-target-sql-file ${file(params.cohort_target_sql).name}"
            inputs << params.cohort_target_sql
        }
        if (params.cpeptide) {
            da << "--cpeptide ${file(params.cpeptide).name}"
            inputs << params.cpeptide
        }
        if (!params.cb_profile) {
            if (!cb_vars.CLOUDOS_API_KEY)
                error "No Cohort Browser API key: set apikey, or export CLOUDOS_API_KEY for a local run."
            if (!cb_vars.CLOUDOS_WORKSPACE_ID)
                error "No workspace id: set workspace_id, or export CLOUDOS_WORKSPACE_ID for a local run."
        }
        // db_name is an alternative name for the schema; --schema wins.
        def schema = params.schema ?: params.db_name
        if (schema)            da << "--schema ${schema}"
        if (params.max_rows)   da << "--max-rows ${params.max_rows}"
        if (params.cb_profile) da << "--cb-profile ${params.cb_profile}"
    } else {
        if (!params.cpeptide)
            error "Please provide --cpeptide (the C-peptide AUC target, both panels) — or --cohort_id to read a Cohort Browser selection instead."
        // Nextflow params use underscores: --arm_subjects (not --arm-subjects). The two arm
        // files go together — guard against silently dropping the treatment feature.
        if ((params.arms && !params.arm_subjects) || (!params.arms && params.arm_subjects))
            error "Provide --arms and --arm_subjects together (both or neither) — the treatment closure needs both files."

        if (params.tidy)         da << "--tidy ${file(params.tidy).name}"
        if (params.aa)           da << "--aa ${file(params.aa).name}"
        if (params.demo)         da << "--demo ${file(params.demo).name}"
        if (params.cpeptide)     da << "--cpeptide ${file(params.cpeptide).name}"
        if (params.arms)         da << "--arms ${file(params.arms).name}"
        if (params.arm_subjects) da << "--arm-subjects ${file(params.arm_subjects).name}"
        inputs = [params.tidy, params.aa, params.demo, params.cpeptide,
                  params.arms, params.arm_subjects].findAll { f -> f }
    }

    data_args  = da.join(' ')

    // Cohort Browser credentials: staged as a small file that each task sources, so they
    // are never interpolated into .command.sh or the trace. Read from params here, at run
    // time. An exported CLOUDOS_* variable wins.
    def cb_env = cohort_mode && !params.cb_profile
        ? channel.of(cb_vars.collect { k, v -> "export ${k}='${v}'" }.join('\n') + '\n')
                 .collectFile(name: 'cohort_browser.env').first()
        : channel.value(file("${projectDir}/assets/NO_CB_ENV"))
    data_files = channel.fromPath(inputs, checkIfExists: true).collect()

    if (params.federated_ridge || params.federated_lasso || params.federated_rf) {
        // Federation boundary — apply the aggregator's federated vectors
        def fa = []
        if (params.federated_ridge) fa << "--ridge-vector ${file(params.federated_ridge).name}"
        if (params.federated_lasso) fa << "--lasso-vector ${file(params.federated_lasso).name}"
        if (params.federated_rf)    fa << "--rf-union ${file(params.federated_rf).name}"
        fed_args  = fa.join(' ')
        fed_files = channel.fromPath([params.federated_ridge, params.federated_lasso,
                                      params.federated_rf].findAll { f -> f },
                                     checkIfExists: true).collect()
        apply_coefficients_process(site, data_args, data_files, fed_args, fed_files, cb_env)
    } else {
        // Single DAG — fit on an external feature list, or chain from this site's select
        if (params.features) {
            feats = channel.value(file(params.features, checkIfExists: true))
        } else {
            select_features_process(site, data_args, data_files, cb_env)
            feats = select_features_process.out.selected
        }
        // Nextflow has no optional `path` input, so a cold round is handed a
        // named stand-in and the module leaves --init-vector off the command line.
        init_ch = channel.value(params.init_vector
                                  ? file(params.init_vector, checkIfExists: true)
                                  : file("${projectDir}/assets/NO_INIT_VECTOR"))
        fit_ridge_process(site, feats, data_args, data_files, init_ch, cb_env)
        fit_lasso_process(site, feats, data_args, data_files, init_ch, cb_env)
        fit_rf_process(site, feats, data_args, data_files, cb_env)
    }
}
