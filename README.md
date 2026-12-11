[![Build and Deploy Sphinx Documentation](https://github.com/NIH-NLM/oadr-cpep-fed-predict-site-nf/actions/workflows/docs.yml/badge.svg)](https://github.com/NIH-NLM/oadr-cpep-fed-predict-site-nf/actions/workflows/docs.yml)
# oadr-cpep-fed-predict-site-nf

This package follows the [Elements of Style in Biomedical Workflow Creation in the Era of Agentic AI](https://science-and-technology-consulting-llc.github.io/elements-of-style-lessons/) Expected Springer-Verlag Fall 2026.

This particular [Nextflow](nextflow.io) workflow was built to illustrate the benefits of federation of data in a privacy preserving manner.  In the case of human data, data for privacy reasons as well (as size and scope) cannot move.  Computation moves to the data.  Federation can permit consensus and aggregation.  Aggregation of coefficients across studies may improve prediction.  

This **oadr-cpep-fed-predict-site-nf** [Nextflow](nextflow.io) workflow uses all the feature and selection features.  The results then will be used by the separate **[oadr-cpep-fed-predict-aggregation-nf](https://github.com/NIH-NLM/oadr-cpep-fed-aggregation-nf)** [Nextflow](nextflow.io) workflow to either build a consensus set of features or to aggregate the coefficients.

Finally, this **oadr-cpep-fed-predict-site-nf** will apply the results from the **[oadr-cpep-fed-predict-aggregation-nf](https://github.com/NIH-NLM/oadr-cpep-fed-aggregation-nf)** aggregation of coefficients to try to build a better prediction model.

## Three Steps in the Nextflow workflow building for Federation Pattern

1. Build or obtain the algorithm while splitting the steps in the algorithm into single-process command-line accessible arguments
2. Build the site specific workflow for selecting features and applying consensus and aggregated coefficients
3. Build the consensus and aggregation workflow
   
### Step 1 - [oadr-cpep](https://github.com/NIH-NLM/oadr-cpep) 

After designing the algorithm, a python package, [oadr-cpep](https://github.com/NIH-NLM/oadr-cpep) was created.  This particular python package builds three prediction models for the C-Peptide AUC for these provided studies, a LASSO model, a Ridge Regression Model and a Random Forest model.  The studies used are from the [ImmPort Shared Database](https://www.immport.org/shared/home).  The selected studies had both autoantibody data collected, demographics as well as the metric of 4-hour C-peptide AUC, which is used to determine the amount of remaining beta-cells in the pancreas.  Important metric when it comes to intervention possibilities in the case of Type 1 Diabetes.  

### Step 2 - [oadr-cpep-fed-predict-site-nf](https://github.com/NIH-NLM/oadr-cpep-fed-predict-site-nf)

This package is the site specific package that executes the feature selection steps, model building and after consensus and aggregation applies the hopefully improved coefficients.

### Step 3 - [oadr-cpep-fed-predict-aggregation-nf](https://github.com/NIH-NLM/oadr-cpep-fed-aggregation-nf)

The consensus and aggregation happens separately as it will combine one to many vectors to create a consensus set of features and/or aggregation of coefficients.  

## Execution

There are 4 steps in the execution, 3 steps happen with the site-specific workflow, 1 step happens with the separate aggregation workflow:

1. Select features  [oadr-cpep-fed-predict-site-nf](https://github.com/NIH-NLM/oadr-cpep-fed-predict-site-nf)
2. Build models  [oadr-cpep-fed-predict-site-nf](https://github.com/NIH-NLM/oadr-cpep-fed-predict-site-nf)
3. Obtain consensus and/or aggregate coefficients [oadr-cpep-fed-predict-aggregation-nf](https://github.com/NIH-NLM/oadr-cpep-fed-aggregation-nf)
4. Apply results  [oadr-cpep-fed-predict-site-nf](https://github.com/NIH-NLM/oadr-cpep-fed-predict-site-nf)

In the case of this design pattern, both these separate workflows use the same python package, oadr-cpep

## Illustration

## Example run with [ImmPort](https://www.immport.org/shared/home) data 

This example assumes that the three packages have been made accessible.  If running on the **[ADAPTS](https://www.autoimmuneinstitute.org/wp-content/smush-avif/2026/02/Congressional-Directive-6-ADAPTS-OADR-GAI.png.avif)** platform, these data are accessible within the platform in S3 buckets. 

Here we assume that a user has cloned the [oadr-cpep](https://github.com/NIH-NLM/oadr-cpep) repository and installed according to the instructions above (## Test locally on a Mac (no Docker)).

The first step is to run and fit the three models, LASSO (which is the means by which features are selected zeroing out features of no utility and saving these as selected features), Ridge regression and Random Forest.

These steps assume you have clone all three of the repositories and this particular example was run locally on a Mac (Apple MP3 Pro, 36 GB Ram, Tahoe 26.5.1).

### Step 1 - clone the repositories

```bash
git clone https://github.com/NIH-NLM/oadr-cpep.git
git clone https://github.com/NIH-NLM/oadr-cpep-fed-predict-site-nf.git
git clone https://github.com/NIH-NLM/oadr-cpep-fed-aggregation-nf.git
```

### Step 2 - set up the environment and build locally the python package

In general, it is best to have a clean environment where you will build and execute the core-python package locally with each of the Nextflow workflows.

For both of the Nextflow workflows, they can use the same environment that is built for the oadr-cpep-fed-predict-site-nf workflow - so we will build this environment and then build the oadr-cpep python package for our local test.  Note I change directory (cd) into the directory where I have cloned the repository.

```bash
cd oadr-cpep-fed-predict-site-nf
conda env create -f environment.yml
conda activate oadr-cpep-nf
```

After activating the environment that will be used to execute both of the Nextflow workflows, we need to install the python package, oadr-cpep, that we will be using.
Note that it is in a different directory but if the clone steps were followed as above, these steps will work as we will do a local navigation.
Note that I change directory to install the oadr-cpep package and then I return to the oadr-cpep-fed-predict-site-nf directory to ready myself for the execution.

```bash
cd ../oadr-cpep
pip install -e .
cd ../oadr-cpep-fed-predict-site-nf
```
### Step 3 - execute the site-specific workflow

This first workflow selects features and builds the model.   Somewhat artificial, as we are simulating federation, we will build models for two studies, SDY524 and SDY569.  In practice this will be done on the ADAPTS platform within each of the separate institutional workspaces.  No data shared, only coefficients.  But we are testing locally.

#### ImmPort SDY524 data

```bash
nextflow run main.nf -profile local \
--site SDY524 \
--panel B \
--aa           ../oadr-cpep/data/aa_524.csv \
--demo         ../oadr-cpep/data/demo_524.csv \
--cpeptide     ../oadr-cpep/data/SDY524_cpeptide_auc_tidy.csv \
--arms         ../oadr-cpep/data/SDY524_arm_or_cohort.txt \
--arm_subjects ../oadr-cpep/data/SDY524_arm_2_subject.txt
```
#### ImmPort SDY569 data

```bash
nextflow run main.nf -profile local \
--site SDY569 \
--panel B \
--aa           ../oadr-cpep/data/aa_569.csv \
--demo         ../oadr-cpep/data/demo_569.csv \
--cpeptide     ../oadr-cpep/data/SDY569_cpeptide_auc_tidy.csv \
--arms         ../oadr-cpep/data/SDY569_arm_or_cohort.txt \
--arm_subjects ../oadr-cpep/data/SDY569_arm_2_subject.txt
```
### Building models for SDY569 data using SDY524 features

To use the selected features from SDY524 on SDY569, and assuming the results have just been run through the command above.

```bash
nextflow run main.nf -profile local \
--site SDY569 \
--panel B \
--aa           ../oadr-cpep/data/aa_569.csv \
--demo         ../oadr-cpep/data/demo_569.csv \
--cpeptide     ../oadr-cpep/data/SDY569_cpeptide_auc_tidy.csv \
--arms         ../oadr-cpep/data/SDY569_arm_or_cohort.txt \
--arm_subjects ../oadr-cpep/data/SDY569_arm_2_subject.txt \
--features     results/SDY524_panelB_selected_features.csv
```

### Step 4 - Aggregating Coefficients

Now we have vectors for each of the models (pkl files for the Random Forest example, where we create a union of Random Forest).

Now we are going to step over to the [oadr-cpep-fed-aggregation-nf](https://github.com/NIH-NLM/oadr-cpep-fed-predict-aggregation-nf) directory and aggregate our coefficients (and union the forests for the random forest algorithm)

To do this, we created a `vectors.csv` that contains the relative path information to our results from `**Steps 1-4**`.

Let's navigate to the aggregation directory:

```bash
cd ../oadr-cpep-fed-predict-aggregation-nf
```

As I said, this step requires a `vectors.csv` file, which looks like this:
```bash
file
../oadr-cpep-fed-predict-site-nf/results/SDY524_from-SDY524_panelB_lasso_vector.csv
../oadr-cpep-fed-predict-site-nf/results/SDY524_from-SDY524_panelB_ridge_vector.csv
../oadr-cpep-fed-predict-site-nf/results/SDY524_from-SDY524_panelB_rf.pkl
../oadr-cpep-fed-predict-site-nf/results/SDY569_from-SDY524_panelB_lasso_vector.csv
../oadr-cpep-fed-predict-site-nf/results/SDY569_from-SDY524_panelB_ridge_vector.csv
../oadr-cpep-fed-predict-site-nf/results/SDY569_from-SDY524_panelB_rf.pkl
```

Note the first line is **file** this is required.

And now we execute the aggregation (the routine, remember is in the oadr-cpep python package itself, accessible in the Nextflow workflow through modules and access to the CLI.

```bash
nextflow run aggregate.nf -profile local \
--aggregation fedavg \
--sheet vectors.csv
```

This deposits the following files in the local **results** directory relative to our `oadr-cpep-fed-predict-aggregation-nf` directory.
A quick `ls -l` shows us the following content:

```bash
ls -l results 
federated_from-SDY524_panelB_lasso_fedavg_vector.csv
federated_from-SDY524_panelB_rf_union.pkl
federated_from-SDY524_panelB_ridge_fedavg_vector.csv
```

### Step 5 - Apply federated results

Ok last step -- now we want to apply these federated results -- to do this we go back to our site directory.

```bash
cd ../oadr-cpep-fed-predict-site-nf
```
First to **SDY524**
```bash
nextflow run main.nf -profile local \
--site SDY524 \
--panel B \
--aa            ../oadr-cpep/data/aa_524.csv \
--demo          ../oadr-cpep/data/demo_524.csv \
--cpeptide      ../oadr-cpep/data/SDY524_cpeptide_auc_tidy.csv \
--arms          ../oadr-cpep/data/SDY524_arm_or_cohort.txt \
--arm_subjects  ../oadr-cpep/data/SDY524_arm_2_subject.txt \
--federated_ridge ../oadr-cpep-fed-predict-aggregator-nf/results/federated_from-SDY524_panelB_ridge_fedavg_vector.csv \
--federated_lasso ../oadr-cpep-fed-predict-aggregator-nf/results/federated_from-SDY524_panelB_lasso_fedavg_vector.csv \
--federated_rf    ../oadr-cpep-fed-predict-aggregator-nf/results/federated_from-SDY524_panelB_rf_union.pkl
```
and then to **SDY569***

```bash
nextflow run main.nf -profile local \
--site SDY569 \
--panel B \
--aa            ../oadr-cpep/data/aa_569.csv \
--demo          ../oadr-cpep/data/demo_569.csv \
--cpeptide      ../oadr-cpep/data/SDY569_cpeptide_auc_tidy.csv \
--arms          ../oadr-cpep/data/SDY569_arm_or_cohort.txt \
--arm_subjects  ../oadr-cpep/data/SDY569_arm_2_subject.txt \
--federated_ridge ../oadr-cpep-fed-predict-aggregator-nf/results/federated_from-SDY524_panelB_ridge_fedavg_vector.csv \
--federated_lasso ../oadr-cpep-fed-predict-aggregator-nf/results/federated_from-SDY524_panelB_lasso_fedavg_vector.csv \
--federated_rf    ../oadr-cpep-fed-predict-aggregator-nf/results/federated_from-SDY524_panelB_rf_union.pkl
```

### Fine - Results

Each result gives a **png**, **svg** and interactive **html** which you can view here:

<!-- two side by side -->
<table>
  <tr>
    <td><img src="docs/source/_static/SDY524_panelB_federated.png" width="380"></td>
    <td><img src="docs/source/_static/SDY569_panelB_federated.png" width="380"></td>
  </tr>
  <tr><td align="center">SDY524 solo vs federated</td><td align="center">SDY569 solo vs federated</td></tr>
</table>


## Running more than one round

Applying the aggregate (Step 5) measures it. It does not *learn* from it: a second
cold fit reproduces the first exactly, because nothing consumes the incoming vector.
`--init_vector` is what closes the loop.

```bash
nextflow run main.nf -profile local \
--site SDY569 \
--panel B \
--iteration 2 \
--emit_json \
--features     results/SDY524_panelB_selected_features.csv \
--init_vector  ../oadr-cpep-fed-predict-aggregator-nf/results/federated_panelB_ridge_iter2.json \
--aa           ../oadr-cpep/data/aa_569.csv \
--demo         ../oadr-cpep/data/demo_569.csv \
--cpeptide     ../oadr-cpep/data/SDY569_cpeptide_auc_tidy.csv \
--arms         ../oadr-cpep/data/SDY569_arm_or_cohort.txt \
--arm_subjects ../oadr-cpep/data/SDY569_arm_2_subject.txt
```

### What it actually does

The site fits the **update** to the aggregate rather than a fresh model. For a prior
`w_in` the usual ridge problem on the residual is, exactly,

```
argmin ||y - Xw||^2 + a||w - w_in||^2  ==  w_in + Ridge(a).fit(X, y - X w_in)
```

so the penalty lands on the step away from the federation instead of on the
coefficients themselves. Two consequences worth knowing:

- **`--ridge_alpha` and `--lasso_alpha` change meaning from round 2 on.** They become
  the cost of disagreeing with the other sites. Raising them keeps a small site closer
  to the aggregate; it is the lever to reach for if later rounds start overfitting.
- **Round 1 is untouched.** With no `--init_vector` the prior is zero, the residual is
  `y`, and the fit is bit-for-bit what it always was.

Note what does *not* work here. `Ridge` has no `warm_start` at all, and the one on
`Lasso` only shortens the path to the same convex optimum — started from a deliberately
wrong vector it converges to the cold solution within 2e-5, so it carries no
information between rounds. The random forest cannot inherit coefficients either; it
iterates the other way, by refitting on the consensus feature space (`--features`)
while the union of forests grows.

### Measured, two sites, panel B

| site | n | model | round 1 (cold) | round 2 (from the aggregate) |
|---|---|---|---|---|
| SDY524 | 72 | ridge | 0.3331 | **0.3457** |
| SDY524 | 72 | lasso | 0.3178 | **0.3254** |
| SDY569 | 10 | ridge | −0.1195 | **+0.1287** |
| SDY569 | 10 | lasso | −0.3647 | **−0.1688** |

5-fold CV R². Every cell improves, and the gain runs inversely to n: +0.013 at the
72-subject site, +0.25 at the 10-subject one, where ridge crosses from worse than
predicting the mean to positive. That is the argument for federating — it buys the most
where there is least to work with.

## Running as a CloudOS Federated Analysis arm

The platform's **Run Federated Analysis** page does the whole loop in one submission:
it runs a *Distributed Workflow* once per data source, collects the outputs into a
design file, and hands that to an *Aggregated Workflow*.

- **Distributed Workflow** → this repository.
- **Aggregated Workflow** → `oadr-cpep-fed-predict-aggregator-nf`.
- **Federated Data Outputs** → three mappings:

  | pattern | value |
  |---|---|
  | `*_ridge_iter*.json` | `ridge` |
  | `*_lasso_iter*.json` | `lasso` |
  | `*_rf_iter*.json` | `rf` |

  One mapping of `*_iter*.json` will not do: three files match per run and a design
  file cell holds one.

- **Data Inputs** → `emit_json = true` is required. Without it no payload is written,
  the output declaration is `optional: true` so nothing fails, and the aggregated
  workflow quietly receives an empty column.

Leave `cohort_id`, `workspace_id`, `apikey` and `site` blank: the orchestrator fills
them per workspace, and `cohort_id` is the only value that differs between arms. The
outputs are labelled with the cohort id when `site` is unset, which is what keeps one
shared parameter table from labelling every arm alike.

`nextflow_schema.json` is what the platform renders that form from. It declares every
parameter the config defines — CloudOS does not tolerate a mix — and carries no
`required` array anywhere, which is what makes each injected parameter optional. Keep
the two in step:

```bash
python3 bin/check_schema.py
```

## Parameters

| Param | Default | Meaning |
|---|---|---|
| `--site` · `--panel` | — · `B` | study id · feature panel (`A`/`B`). `--site` may be omitted in cohort mode, where the cohort id labels the outputs |
| `--features` | null | fit on this external feature list (skips select) |
| `--init_vector` | null | the previous round's aggregate, to fit the **update** to (ridge + lasso) |
| `--federated_ridge`/`_lasso`/`_rf` | null | apply these federated vectors (runs apply) |
| `--ridge_alpha` · `--lasso_alpha` · `--n_trees` | 1.0 · 0.008 · 200 | model params |
| `--n_boot` · `--seed` · `--outdir` | 2000 · 42 · `results` | CI resamples · seed · publishDir |
| `--iteration` · `--emit_json` | 1 · false | federated round stamped on outputs · also write the JSON exchange payload |

**Input — one source or the other.** Pass the study's data files, or a Cohort
Browser selection. They are mutually exclusive and everything downstream is identical.

*Files (local / off-platform):*

| Param | Default | Meaning |
|---|---|---|
| `--cpeptide` | — | C-peptide AUC target (required in file mode) |
| `--tidy` | — | Panel A features |
| `--aa` · `--demo` | — | Panel B features |
| `--arms` · `--arm_subjects` | — | Panel B treatment files (together, or neither) |

*Cohort Browser (on the Lifebit platform):*

| Param | Default | Meaning |
|---|---|---|
| `--cohort_id` | null | cohort id, from the Cohort Browser URL |
| `--cohort_sql` | null | `.sql` file: `person_id`, `measurement_concept_id`, `value_as_number` |
| `--cohort_target_sql` | null | `.sql` file: `person_id` + the target — or use `--cpeptide` as a local target |
| `--schema` | null | OMOP schema override. Left blank it is **discovered from `--cohort_id`** |
| `--max_rows` | 1000000 | refuse a query matching more rows than this |
| `--cb_profile` | null | `cloudos-cb-py` profile name (default: configured from the environment) |
| `--site_id` · `--workspace_id` · `--base_url` | null · null · `https://cloudos.lifebit.ai` | the platform's spellings; `--site` wins over `--site_id` |
| `--apikey` | null | declared so the platform can fill it from a workspace secret — prefer the environment, see below |
| `--cloudos_workspace_id` · `--cloudos_base_url` | null · null | deprecated spellings, still honoured |

**The schema is discovered, not typed.** These studies live in different schemas
(`immport_sdy524_omop_c`, `immport_sdy569_omop_c`, …), but a federated run hands every
arm the same parameter table, so a schema named there could only ever be right for one
of them. Write `@schema@` in the query instead and it is resolved from the cohort:

```sql
FROM @schema@.measurement m
```

A query that names its own schema never triggers a lookup, so anything written before
this keeps working offline unchanged. `@` rather than `$` because `$` is live in both
Groovy and bash, and rather than `{{ }}` because that is how the platform marks a value
it has not filled in yet.

The cohort serves OMOP, so the queries select concept ids and the **concept id** is
what travels into the coefficient payloads — which is how two sites combine the same
clinical entity without agreeing on column names.

Run discovery first; there is no list-cohorts call and no way to see a cohort's
shape offline:

```bash
oadr-cpep describe-cohort --cohort-id <cohort-id>
```

Then a cohort run:

```bash
nextflow run main.nf --site SDY524 --panel B \
  --cohort_id <cohort-id> \
  --cohort_sql        ../oadr-cpep/data/features_omop.sql \
  --cohort_target_sql ../oadr-cpep/data/target_omop.sql
```

**Give credentials through the environment.** The client reads `CLOUDOS_API_KEY` and
`CLOUDOS_WORKSPACE_ID` from the task environment (see the `env` block in
`nextflow.config`), and an exported value always wins over a parameter. `--apikey`
exists only so CloudOS can render the field for the orchestrator to fill from a
workspace secret; the two routes are not equivalent. Measured on a real run with a
dummy key:

| route | `.command.sh` | trace | `.nextflow.log` | `.command.run` |
|---|---|---|---|---|
| `--apikey <key>` | 0 | 0 | **1** | 1 per task |
| `export CLOUDOS_API_KEY` | 0 | 0 | **0** | 1 per task |

Nextflow writes the resolved parameters into the launch log, so a key passed as a
parameter ends up on disk at the head node. Neither route reaches `.command.sh` or the
trace, because the value is routed into the task environment and never interpolated
into a process script. On the Lifebit platform the job environment already
carries them; for a local run, export them before `nextflow run`. The client also
requires Bastion enabled on the workspace, and the cohort must be in the same
workspace as the run.

## Layout

```
main.nf              single DAG (select → fit) + --features / --init_vector / --federated_* entries
modules/oadr_cpep/   select_features, fit_ridge, fit_lasso, fit_rf, apply_coefficients
nextflow.config      params + container + the `local` profile
nextflow_schema.json what CloudOS renders its parameter form from
bin/check_schema.py  keeps the schema and the config in step
assets/              NO_INIT_VECTOR — the stand-in for a cold round
environment.yml      conda env for local (no-Docker) testing
docs/                Sphinx (auto-generated from the .nf docblocks) → GitHub Pages
```

## Companion repositories

* Main Python Package: [oadr-cpep](https://github.com/NIH-NLM/oadr-cpep)
* Site specific workflow: [oadr-cpep-fed-predict-site-nf](https://github.com/NIH-NLM/oadr-cpep-fed-predict-site-nf) (here)
* Consensus and Aggregation specific workflow: [oadr-cpep-fed-predict-site-nf](https://github.com/NIH-NLM/oadr-cpep-fed-predict-aggregation-nf)

## Citation

Bhattacharya S, Dunn P, Thomas CG, Smith B, Schaefer H, Chen J, Hu Z, Zalocusky KA, Shankar RD, Shen-Orr SS, Thomson E, Wiser J, Butte AJ. ImmPort, toward repurposing of open access immunological assay data for translational and clinical research. Sci Data. 2018 Feb 27;5:180015. doi: 10.1038/sdata.2018.15. PMID: 29485622; PMCID: PMC5827693.

Kong YM, Dahlke C, Xiang Q, Qian Y, Karp D, Scheuermann RH. Toward an ontology-based framework for clinical research databases. J Biomed Inform. 2011 Feb;44(1):48-58. doi: 10.1016/j.jbi.2010.05.001. Epub 2010 May 10. PMID: 20460173; PMCID: PMC2953614.

The data supporting this publication is available at ImmPort (immport.org) under study accession SDY524, SDY569, SDY797, SDY1737.

