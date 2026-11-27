# The Learning Warehouse: the labs

The hands-on labs for **The Learning Warehouse: MLOps in SQL with BigQuery ML**, the first book in the Governed MLOps
on Google Cloud series, by Rakesh Gupta.

An online gift retailer's data arrives in BigQuery. Dataform (or dbt) turns it into clean history and weekly feature
tables. BigQuery ML trains models on them in plain SQL. The models are gated, approved by a named person, promoted to
a separate prod project, scored every week, watched for drift and retrained. Everything you need is in this
repository, and this page takes you through it from an empty Google Cloud project to the weekly at-risk list.

The data is invented: no record describes a real person or business. Code: Apache 2.0 (see [LICENSE](LICENSE) and
[NOTICE](NOTICE)).

## Contents

1. [What is in the repository](#what-is-in-the-repository)
2. [How it maps to the book](#how-it-maps-to-the-book)
3. [Before you start](#before-you-start)
4. [How it fits together](#how-it-fits-together)
5. [Set up Google Cloud, option A: Terraform](#set-up-google-cloud-option-a-terraform)
6. [Set up Google Cloud, option B: the scripts](#set-up-google-cloud-option-b-the-scripts)
7. [Load the data](#load-the-data)
8. [Build silver and gold: Dataform or dbt](#build-silver-and-gold-dataform-or-dbt)
9. [Run the labs, chapter by chapter](#run-the-labs-chapter-by-chapter)
10. [GitHub Actions](#github-actions)
11. [What it costs, and how to keep it to pennies](#what-it-costs-and-how-to-keep-it-to-pennies)
12. [Tear it all down](#tear-it-all-down)
13. [Troubleshooting](#troubleshooting)
14. [Security notes](#security-notes)

## What is in the repository

| Folder | What it holds |
|---|---|
| [`terraform/`](terraform) | everything the labs need in Google Cloud, in one `terraform apply` (option A) |
| [`deploy/`](deploy) | the same set-up as Python and shell scripts (option B), plus promotion and scheduling |
| [`data/`](data) | the data generator and the bronze loader |
| [`dataform/`](dataform) | the Dataform project: silver and gold tables, data quality checks (assertions) |
| [`dbt/`](dbt) | the same pipeline in dbt Core, with tests |
| [`labs/chNN/`](labs) | the SQL for each chapter, and what the book saw (`.out.txt`) |
| [`tools/run_sql.py`](tools/run_sql.py) | runs a lab file from a terminal |
| [`.github/workflows/`](.github/workflows) | pull request checks, Dataform deployment, model promotion |
| [`pipewright/`](pipewright) | the lapse model as a Pipewright use case |
| [`docs/`](docs) | the GitHub Actions guide and the diagrams on this page |

## How it maps to the book

| Chapter | Title | Uses |
|---|---|---|
| 1 | Machine learning without leaving SQL | `labs/ch01/` |
| 2, 3 | Machine learning from zero; Governance | reading only |
| 4 | Projects, datasets and who can see what | `labs/ch02/`, `terraform/` or `deploy/` |
| 5, 6 | Networks and security; Data and data quality | reading only |
| 7 | How data arrives in BigQuery | `data/` |
| 8 | Bronze, silver and gold with Dataform | `dataform/`, `deploy/deploy_dataform.py` |
| 9 | The same pipeline with dbt | `dbt/` |
| 10 | Data contracts: checks that stop bad data | `labs/ch06/`, `dataform/`, `dbt/` |
| 11 | Features without leakage | `labs/ch07/` |
| 12 | Lapse risk with boosted trees | `labs/ch08/` |
| 13 | Customer segments with k-means | `labs/ch09/` |
| 14 | Demand forecasts with ARIMA_PLUS | `labs/ch10/` |
| 15 | Evaluation gates in SQL | `labs/ch11/` |
| 16 | Explaining predictions | `labs/ch12/` |
| 17 | Versions, the Model Registry and promotion | `labs/ch13/`, `deploy/promote_model.py` |
| 18 | Weekly batch scoring | `labs/ch14/`, `deploy/schedule_scoring.py` or Terraform |
| 19 | Serving layers: from the warehouse to an app | reading only |
| 20 | Monitoring drift with SQL | `labs/ch15/` |
| 21 | Retraining with a human in the loop | `labs/ch16/` |
| 22 | CI/CD for SQL in GitHub | `.github/workflows/`, [docs/github-actions.md](docs/github-actions.md) |
| 23 | Lineage, cost and security | a query in the chapter |
| 24 | End to end | all of the above |
| 25 | Where a platform helps: Pipewright | `pipewright/` |

The `labs/` folders keep the numbering of the book's first edition, so a folder's number is not always its
chapter's. The table above, and [labs/README.md](labs/README.md), give the right pairs.

## Before you start

| You need | Version | Why |
|---|---|---|
| Two Google Cloud projects with billing turned on | | `TEST` for building and training, `PROD` for the promoted model and the weekly list. New accounts get free credits |
| Owner on both projects (simplest), or the roles in [Who may run the set-up](#who-may-run-the-set-up) | | the set-up creates service accounts and grants roles |
| [Google Cloud CLI](https://cloud.google.com/sdk/docs/install) (`gcloud`, `bq`) | any recent | signing in, and a few commands in the labs |
| Python | 3.11 or later | the data generator, the loader, the deploy scripts, dbt |
| Git | any recent | cloning the repository |
| [Terraform](https://developer.hashicorp.com/terraform/install) (option A only) | 1.5 or later; 1.6 or later to adopt existing resources | `terraform/` |
| [GitHub CLI](https://cli.github.com/) (`gh`), Chapter 22 only | 2.x | the GitHub environment and its secrets |
| Node.js, optional | 20 | compiling the Dataform project on your laptop, as the pull request check does |

Clone the repository, make a Python environment and sign in:

```bash
git clone https://github.com/fluxorsoft/the-learning-warehouse.git
cd the-learning-warehouse
python -m venv .venv
.venv/bin/pip install -r requirements.txt -r dbt/requirements.txt      # Windows: .venv\Scripts\pip
gcloud auth login                         # for gcloud and bq
gcloud auth application-default login     # for Python, dbt and Terraform
```

In the commands on this page, replace `TEST` and `PROD` with your two project IDs. Everything lives in one location,
`europe-west2` (London). You may choose another, but use the same one everywhere: see
[BigQuery locations](#bigquery-locations).

## How it fits together

![The lab across two projects](docs/diagrams/architecture.png)

- **Test project.** Bronze, silver and gold datasets, the Dataform repository that builds them, the training tables
  and models (`gift_ml`), and the Vertex AI Model Registry entries. Also the keyless sign-in for GitHub Actions.
- **Prod project.** Only what the business relies on: the promoted model, the record of who approved it, and the
  weekly at-risk list. A separate project means an experiment in test can never overwrite the model the retention
  team is using.
- **Identities.** Each robot has its own service account with only the rights it needs: `dataform-gift` runs the
  SQL, `gift-scoring` runs the weekly scoring, `dataform-deploy` deploys from GitHub. People sign in as themselves.

The data's path, from arrival to the list:

![From arrival to the weekly list](docs/diagrams/data-flow.png)

The `.drawio` sources are next to the pictures in [docs/diagrams](docs/diagrams): open them in
[draw.io](https://www.drawio.com/) to change them.

## Set up Google Cloud, option A: Terraform

Terraform creates everything the labs need in Google Cloud in one step, and removes it again in one step. It does
**not** load data, push the Dataform code or train anything: those stay in the chapters, where the book explains them.

![What terraform apply creates](docs/diagrams/terraform-creates.png)

| File | What it holds |
|---|---|
| [`versions.tf`](terraform/versions.tf) | Terraform 1.5 or later; the Google provider pinned to major version 8 |
| [`variables.tf`](terraform/variables.tf) | your projects, the region, the GitHub repository, the on/off switches |
| [`apis.tf`](terraform/apis.tf) | the APIs each project needs |
| [`test_project.tf`](terraform/test_project.tf) | datasets, `dataform-gift`, the Dataform repository and schedules |
| [`prod_project.tf`](terraform/prod_project.tf) | prod `gift_ml`, `gift-scoring`, the weekly scheduled query |
| [`github_ci.tf`](terraform/github_ci.tf) | Workload Identity Federation for GitHub Actions, `dataform-deploy`, optional `gift-promote` |
| [`outputs.tf`](terraform/outputs.tf) | everything the labs and GitHub need, printed after `apply` |
| [`terraform.tfvars.example`](terraform/terraform.tfvars.example) | a starting point for your settings |
| [`imports.tf.example`](terraform/imports.tf.example) | adopting resources the scripts already made |
| [`backend.tf.example`](terraform/backend.tf.example) | keeping the state in Cloud Storage (optional) |

### Step 1: your settings

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Open `terraform.tfvars` and set at least `test_project`, `prod_project` and `github_repo` (your copy of the
repository, as `owner/name`). Git ignores `terraform.tfvars`.

Then ask GitHub which token subject your repository uses:

```bash
gh api repos/<owner>/<name>/actions/oidc/customization/sub
```

If the answer has `"use_immutable_subject":true` and a `sub_claim_prefix` such as
`repo:<owner>@12345678/<name>@87654321`, set `github_subject_prefix` to that prefix in `terraform.tfvars`. Without it
the binding names the wrong subject and GitHub Actions cannot sign in. Many organisations, including the book's,
use the immutable subject.

The switches, all of which you can change later and apply again:

| Variable | Default | Turn it on when | What it adds |
|---|---|---|---|
| `enable_github_ci` | `true` | (on from the start) | the Workload Identity pool and provider, `dataform-deploy` (Chapter 22) |
| `enable_dbt_datasets` | `true` | (on from the start) | `gift_dbt_silver`, `gift_dbt_gold`, `gift_dbt_tests` (Chapter 9) |
| `enable_dataform_schedules` | `false` | Chapter 8 asks for the schedules | `silver-hourly` and `gold-weekly` |
| `enable_weekly_scoring` | `false` | after Chapter 17 has promoted a model to prod | the scheduled query "weekly lapse scoring" (Chapter 18) |
| `enable_promote_ci` | `false` | Chapter 22, to promote from GitHub | `gift-promote`, the promote-model workflow's identity |
| `delete_tables_on_destroy` | `false` | just before tearing down | lets `terraform destroy` delete datasets that hold tables |

Anything that runs on a timer is off until the book asks for it: a schedule runs, and costs a little, whether you
are reading that week or not.

### Step 2: init and plan

```bash
terraform init      # downloads the Google provider into .terraform/ (ignored by Git)
terraform plan      # shows what it would create; changes nothing
```

On fresh projects the plan ends with `Plan: 43 to add, 0 to change, 0 to destroy.` (53 with every switch on). Read
it: every line is a resource from the diagram above. If you ran the scripts before, see
[Adopting what the scripts made](#adopting-what-the-scripts-made) first.

### Step 3: apply

```bash
terraform apply     # shows the plan again and asks "Do you want to perform these actions?": type yes
```

It takes two or three minutes, most of it turning on APIs and a one-minute pause that lets new IAM grants reach
every Google server before anything uses them.

### Step 4: the outputs

```bash
terraform output                       # everything
terraform output -raw wif_provider     # one value
terraform output -raw github_setup     # the GitHub commands for Chapter 22
```

| Output | Used for |
|---|---|
| `test_datasets`, `prod_dataset` | the datasets, as `project.dataset` |
| `dataform_repository`, `dataform_schedules` | the Dataform repository and the schedules Terraform made |
| `dataform_runs_service_account` | `dataform-gift`, the identity the Dataform runs use |
| `scoring_service_account` | `gift-scoring`, the identity the weekly scoring uses |
| `dataform_service_agent`, `transfer_service_agent` | Google's own agents, allowed to act as those two |
| `wif_provider` | the `GCP_WIF_PROVIDER` secret in GitHub |
| `deploy_service_account`, `promote_service_account` | the `GCP_DEPLOY_SA` and `GCP_PROMOTE_SA` secrets |
| `github_subject` | the only GitHub token subject allowed to act as them |
| `github_setup` | ready-made `gh` commands for the GitHub side |

### Step 5: push the Dataform code

Terraform made an empty Dataform repository. Put the code in it (Chapter 8 explains every step):

```bash
cd ..
python deploy/deploy_dataform.py deploy --project TEST --no-schedules   # schedules off (the default)
python deploy/deploy_dataform.py deploy --project TEST                  # once enable_dataform_schedules = true
```

`deploy` pushes the code, compiles it and stores the result in the `production` release configuration. It needs no
rights beyond Dataform: Terraform already made the identities and grants. Without `--no-schedules` it would create
the two schedules itself, outside Terraform. Now continue with [Load the data](#load-the-data).

### Adopting what the scripts made

If you (or the book's earlier chapters) ran the scripts in option B first, the datasets and the Dataform repository
already exist, and `terraform apply` would fail with `Error 409: Already Exists`. Adopt them instead:

```bash
cp imports.tf.example imports.tf      # Git ignores imports.tf
terraform plan -out tfplan            # "will be imported" for each one; delete the blocks for what you do not have
terraform apply tfplan                # applies exactly the plan you read: imports, creates the rest, deletes nothing
rm imports.tf tfplan                  # done: they are in the state now
```

Saving the plan with `-out` and applying that file means Terraform does exactly what you read, and nothing that
changed in between. Before you apply, check the last line says `0 to destroy` and that no resource is marked `-/+`
(replace). On the book's own projects, after the scripts had made everything, it read
`Plan: 10 to import, 33 to add, 9 to change, 0 to destroy.`

What adopting changes, which the plan shows: a description and two labels (`layer`, `tutorial`) on each dataset, and
on the Dataform repository a Terraform-only setting that lets `destroy` remove it with its workspaces. No data is
touched. Service accounts need no import: `create_ignore_already_exists` adopts an existing one. IAM grants and APIs
need none either: granting a role someone already has, or turning on an API that is on, changes nothing. So the plan
lists the service accounts, the APIs and the grants as `will be created` even when they exist: that is expected, and
applying them leaves the existing ones as they are.

Every grant in `terraform/` is a `google_*_iam_member`: it adds one member to one role and never removes anyone
else. Nothing here uses `*_iam_policy` or `*_iam_binding`, which would replace a whole policy.

Run `terraform plan` once more after the apply. It should say `No changes. Your infrastructure matches the
configuration.`

> **Shared accounts.** If an existing service account with the same ID is used by other work (for example a
> `dataform-deploy` that another repository's CI also uses), Terraform adopts it. Applying is safe: its grants are
> added next to the other work's, which stay (the book's projects were checked after the apply). But
> `terraform destroy` would then delete the account, and the other work with it. If you will ever tear down with
> Terraform, set `deploy_service_account_id` to a new ID, such as `gift-dataform-deploy`, before you apply.

### Keeping the state in Cloud Storage

By default Terraform keeps its record of what it made (the state) in `terraform/terraform.tfstate` on your laptop
(and, from the second apply on, the previous version in `terraform.tfstate.backup`). Git ignores both. Keep them: the state is how Terraform knows
which resources it manages, so without it the next `plan` would try to create everything again (and you would have
to adopt it all over again with `imports.tf`). Back the file up if the laptop is your only copy.

A local file is fine for one person. For a team, or to keep it safe and shareable, store it in a Cloud Storage
bucket: follow the three steps in [`backend.tf.example`](terraform/backend.tf.example) (make a bucket with
versioning, copy the file to `backend.tf`, run `terraform init -migrate-state`). The bucket costs pennies a year.

### Who may run the set-up

Owner on both projects is simplest. Without it, the person running Terraform or the scripts needs: Service Usage
Admin, Service Account Admin, Project IAM Admin, BigQuery Admin, Dataform Admin, Workload Identity Pool Admin, and
Service Account User on `gift-scoring` (a scheduled query names the account it runs as).

## Set up Google Cloud, option B: the scripts

The scripts the book uses chapter by chapter create the same things, one step at a time. They are safe to run again.

```bash
python data/load_bronze.py --project TEST                       # Chapter 7: gift_bronze (after data/generate.py)
python deploy/deploy_dataform.py setup --project TEST           # Chapter 8: datasets, dataform-gift, repository, schedules
python deploy/schedule_scoring.py --prod-project PROD \
    --features-project TEST                                     # Chapter 18: gift-scoring and the weekly query
bash deploy/setup_github_ci.sh TEST <owner>/<repo>              # Chapter 22: keyless sign-in for GitHub Actions
```

Add `--no-schedules` to `deploy_dataform.py setup` to leave the two schedules out. `gift_ml` in test is created by
the first lab that needs it; in prod, create it before Chapter 17:

```bash
bq mk --dataset --location europe-west2 PROD:gift_ml
```

| | Option A: Terraform | Option B: the scripts |
|---|---|---|
| How | one `terraform apply` | one script per chapter |
| Undo | one `terraform destroy` | the list in [Tear it all down](#tear-it-all-down) |
| Shows you | the whole design at once | each piece where the book explains it |
| Schedules | off until you turn them on | created by `setup`, unless `--no-schedules` |

You can start with B and move to A later: see [Adopting what the scripts made](#adopting-what-the-scripts-made).

## Load the data

Chapter 7. Make two years of the retailer's history on your laptop and load it into bronze:

```bash
python data/generate.py                          # data/out/*.parquet, about 60 MB, under a minute
python data/load_bronze.py --project TEST        # four bronze tables, about a minute and a half
```

`generate.py --customers 1000` makes a smaller set for a quick try. The four tables look as Datastream, a Pub/Sub
BigQuery subscription, Kafka Connect and dlt would write them, mess included: about 1% of changes arrive twice, some
arrive late. Loading again replaces bronze; then rebuild silver and gold with `--full-refresh` (Dataform) or
`dbt build --full-refresh`.

## Build silver and gold: Dataform or dbt

Both build the same tables from the same bronze. Dataform runs in Google Cloud as `dataform-gift`; dbt runs on your
laptop as you. They write different datasets, so they never clash.

**Dataform** (Chapter 8):

```bash
python deploy/deploy_dataform.py run --project TEST       # runs every action now and waits: 2 to 3 minutes
python deploy/deploy_dataform.py status --project TEST    # the schedules and the last runs
```

It writes `gift_silver`, `gift_gold` and `gift_assertions`. The schedules, if on, run silver every hour at :15 and
gold on Mondays at 04:00 London time.

**dbt** (Chapter 9), see also [dbt/README.md](dbt/README.md):

```bash
cd dbt
DBT_PROJECT=TEST ../.venv/bin/dbt build --profiles-dir .  # PowerShell: $env:DBT_PROJECT="TEST"; ..\.venv\Scripts\dbt build --profiles-dir .
```

It writes `gift_dbt_silver` and `gift_dbt_gold`, and runs the tests. Under a minute.

## Run the labs, chapter by chapter

[labs/README.md](labs/README.md) lists every lab file in order, where it runs and how long it takes. Each `.sql` file
can be pasted into the BigQuery console, or run from a terminal:

```bash
python tools/run_sql.py labs/ch08/train.sql --project TEST
```

The usual path through the book:

1. **Chapters 1 to 6.** Read; run `labs/ch01/` once bronze is loaded and `labs/ch02/` (replace you@example.com with
   your own sign-in).
2. **Chapters 7 to 10.** Load the data, build silver and gold with Dataform and dbt, then break a contract on purpose
   (`labs/ch06/`) and watch both stop.
3. **Chapters 11 to 16.** Build the training table, train, segment, forecast, gate and explain, all in test
   (`labs/ch07/` to `labs/ch12/`). Training the main model takes about 16 minutes.
4. **Chapter 17.** Promote the model to prod with `deploy/promote_model.py`: the gate, the copy, the record.
5. **Chapter 18.** Score this week's customers (`labs/ch14/`), then schedule it: set `enable_weekly_scoring = true`
   and `terraform apply` (option A) or run `deploy/schedule_scoring.py --run-now` (option B).
6. **Chapters 20 and 21.** Drift, performance and retraining (`labs/ch15/`, `labs/ch16/`).
7. **Chapter 22.** CI/CD: see the next section.

Files ending in `.out.txt` are what the book saw, so you can compare.

## GitHub Actions

Chapter 22. Three workflows in [.github/workflows](.github/workflows):

| Workflow | When | Needs Google Cloud |
|---|---|---|
| `checks.yml` | every pull request | no: Dataform compiles, dbt parses, Python passes `ruff` |
| `deploy-dataform.yml` | a merge to `main` that changes `dataform/` | yes, as `dataform-deploy`, without a key |
| `promote-model.yml` | by hand, with a candidate and a reason | yes, as `gift-promote`, without a key |

![CI/CD with Workload Identity Federation](docs/diagrams/cicd-wif.png)

GitHub gives each job a short-lived token saying which repository and environment it runs in. Google Cloud checks it
against three locks: the provider accepts **your repository only**, only jobs in the **`production` environment**
may act as the deploy identity, and that identity may **only update Dataform**. No key is stored anywhere.

With option A, Terraform made the Google Cloud side. Make the GitHub side by running the commands it printed:

```bash
cd terraform
terraform output -raw github_setup      # read them first
terraform output -raw github_setup | bash
```

They create the `production` environment with the secrets `GCP_PROJECT`, `GCP_DEPLOY_SA`, `GCP_WIF_PROVIDER` and the
variable `GCP_LOCATION`. While the Dataform schedules are off in Terraform, they also set `DATAFORM_SCHEDULES=off`,
so that a deployment from GitHub does not create the schedules behind Terraform's back. With
`enable_promote_ci = true` they add `GCP_PROMOTE_SA`, `GCP_PROD_PROJECT` and `TEST_TABLE` for the promote workflow.

With option B, `deploy/setup_github_ci.sh` does both sides. Either way, then try it:

```bash
gh workflow run deploy-dataform      # or merge a pull request that changes dataform/
gh run watch
```

**Required reviewers.** To make every deployment and promotion wait for a named person, add required reviewers to
the `production` environment (repository Settings, Environments, production). They are free on public repositories;
private ones need a paid GitHub plan.

If your repository uses GitHub's immutable token subject, set `github_subject_prefix` (see `variables.tf`). The full
guide, with every error message and its fix: [docs/github-actions.md](docs/github-actions.md).

## What it costs, and how to keep it to pennies

Most of what the labs create costs nothing while it sits there:

| Item | Cost |
|---|---|
| APIs, service accounts, IAM grants, Workload Identity Federation | free |
| The Dataform repository | free; you pay only for the BigQuery jobs its runs start |
| Storage: bronze, silver, gold and the models | a few hundred MB, inside BigQuery's free 10 GiB a month |
| Queries | a few GB a day of building, inside BigQuery's free 1 TiB of queries a month |
| Model training (`CREATE MODEL`) | the biggest item: priced per amount of data processed, at higher rates than queries, with its own small free allowance |
| Schedules (Dataform and the weekly query) | each run is a small query; the hourly one runs 168 times a week |

In the book's own day of building the data and model chapters, nine `CREATE MODEL` jobs processed about 57 GiB and
all the other jobs together about 4 GiB (Chapter 23 shows the query to see yours). Check
[BigQuery pricing](https://cloud.google.com/bigquery/pricing) for today's prices in your region.

Habits that keep the bill to pennies:

- **Leave the schedules off** until a chapter needs them, and turn them off again after it
  (`enable_dataform_schedules = false`, `enable_weekly_scoring = false`, `terraform apply`).
- **Train once per chapter.** Re-running `labs/ch08/train.sql` is the most expensive thing you can do by accident.
- **Try with fewer customers first:** `python data/generate.py --customers 1000`.
- **Set a budget alert** on both projects (Billing, Budgets and alerts), so a mistake is noticed in hours.
- **Tear it down** when you finish the book.

## Tear it all down

**Option A.** One command removes everything Terraform made:

```bash
cd terraform
# 1. allow it to delete datasets that hold tables: set delete_tables_on_destroy = true in terraform.tfvars, then
terraform apply
# 2. remove it all
terraform destroy      # shows what it will delete and asks you to type yes
```

That deletes the datasets and every table and model in them, the Dataform repository with its workspace, release
configuration and schedules, the scheduled query, the service accounts and their grants, and the Workload Identity
pool and provider. It leaves the APIs on (they cost nothing, and other work may use them).

**Delete by hand** what Terraform did not make:

| What | Where | Remove with |
|---|---|---|
| Model Registry model `gift_lapse_risk` (Chapters 17 and 21) | TEST | Vertex AI, Model Registry, or `gcloud ai models delete gift_lapse_risk --region europe-west2 --project TEST` |
| The `production` environment and its secrets | GitHub | `gh api --method DELETE repos/<owner>/<repo>/environments/production` |
| The Data Lineage API, if you turned it on (Chapter 23) | both | `gcloud services disable datalineage.googleapis.com --project TEST` (and PROD) |
| The generated data and dbt's files | your laptop | delete `data/out/` and `dbt/target/` |
| The state bucket, if you made one | TEST | `gcloud storage rm -r gs://<bucket>` |

A deleted Workload Identity pool is kept for 30 days and blocks its name. To set up again within that time, set
`wif_pool_id` to a new name.

**Option B.** Remove what the scripts made: the list in [labs/README.md](labs/README.md#what-the-labs-create-and-how-to-remove-it)
and the last section of [docs/github-actions.md](docs/github-actions.md#removing-it). Pause or delete the schedules
first: they are the only thing that costs money while you are away.

## Troubleshooting

### A new grant has not arrived yet

IAM takes from a few seconds to a few minutes to apply a new grant everywhere. Right after a set-up you may see:

- `Permission denied ... iam.serviceAccounts.getAccessToken` or "the Dataform service agent cannot generate tokens"
  on the first Dataform run;
- `The transfer user is not valid` on the first scoring run;
- `Permission 'iam.serviceAccounts.getAccessToken' denied` in the first GitHub deployment.

**Fix:** wait two or three minutes and run it again. Terraform already pauses for a minute before it creates the
schedules and the scheduled query, but the first run you start yourself may still be early.

### The scheduled query fails with a token error

The BigQuery Data Transfer Service runs the weekly query **as** `gift-scoring`. To do that, Google's own Data
Transfer Service agent (`service-<project-number>@gcp-sa-bigquerydatatransfer.iam.gserviceaccount.com`) needs the
**Service Account Token Creator** role on `gift-scoring`. New projects do not get this automatically. Errors look
like `The transfer user is not valid`, `Failed to get an access token` or `... does not have
iam.serviceAccounts.getAccessToken`.

**Fix:** Terraform grants it (`dts_agent_token_creator`), and so does `schedule_scoring.py`. If you made the
scheduled query by hand in the console, run either of them, wait a few minutes, then run the query again
(`schedule_scoring.py --run-now`, or Run transfer now in the console). The same rule applies to Dataform: its agent
needs Token Creator on `dataform-gift`.

### BigQuery locations

A query runs in one location and can only read datasets in that location. If you see `Not found: Dataset
TEST:gift_gold was not found in location US`, the query ran in the wrong place.

- In the console: More, Query settings, Location: `europe-west2`.
- From a terminal: `tools/run_sql.py` uses `europe-west2`; pass `--location` for another.
- A dataset's location cannot change. If you created one in the wrong place, delete it and create it again (or let
  `terraform apply` do it).
- Both projects must use the same location: the weekly scoring reads gold in TEST and writes to PROD in one query.

### Terraform

| Message | Cause | Fix |
|---|---|---|
| `Error 409: Already Exists` | the scripts (or an earlier apply) made it | [Adopting what the scripts made](#adopting-what-the-scripts-made) |
| `Cannot import non-existent remote object` | an import block for something you do not have | delete that block from `imports.tf` |
| `Error 403: ... API has not been used in project` | an API was turned on seconds ago | run `terraform apply` again |
| `cannot delete dataset ... still in use` / `is not empty` | `delete_tables_on_destroy` is `false` | set it to `true`, `terraform apply`, then `terraform destroy` |
| `x509: certificate signed by unknown authority` | a company proxy or antivirus inspects HTTPS | point `SSL_CERT_FILE` at your company's certificate bundle; if it still fails, run Terraform in WSL or Docker |
| `Error 409 ... workloadIdentityPools ... already exists` after a destroy | the deleted pool is kept for 30 days | set `wif_pool_id` to a new name |

### GitHub Actions

See the troubleshooting table in [docs/github-actions.md](docs/github-actions.md#troubleshooting).

## Security notes

- **No keys.** No service account key is created anywhere. People sign in as themselves; GitHub Actions uses
  Workload Identity Federation, with tokens that expire within an hour.
- **Least privilege.** Each identity has only what its one job needs:

  | Identity | Project roles | Dataset roles | May act as |
  |---|---|---|---|
  | `dataform-gift` | BigQuery Job User (TEST) | reads `gift_bronze`; writes `gift_silver`, `gift_gold`, `gift_assertions` | |
  | `gift-scoring` | BigQuery Job User (PROD) | writes PROD `gift_ml`; reads TEST `gift_gold` | |
  | `dataform-deploy` | Dataform Editor (TEST) | none: it cannot read data | `dataform-gift` |
  | `gift-promote` (optional) | BigQuery Job User (PROD) | writes PROD `gift_ml`; reads TEST `gift_ml` | |
  | Dataform service agent | | | `dataform-gift` (Token Creator) |
  | Data Transfer Service agent | | | `gift-scoring` (Token Creator) |

- **Narrow sign-in.** The Workload Identity provider accepts tokens from one repository; only the `production`
  environment may use the CI identities. Add required reviewers to that environment to put a person in front of
  every deployment and promotion.
- **Separate prod.** Nothing in TEST can write to PROD except the promotion, which is gated and recorded in
  `model_approvals`, a table that is only ever added to.
- **Keep your settings private.** `terraform.tfvars`, `imports.tf`, `backend.tf` and the state are ignored by Git.
  The state holds names and settings, not passwords, but treat it as private.
- **Invented data.** No real person is in the data; customers are IDs only. Use example.com addresses in examples.
- **GitHub secrets.** The project ID, service account and provider are stored as secrets only so that GitHub hides
  them in logs. None of them grants access on its own.
