# CI/CD with GitHub Actions

Two workflows in [.github/workflows](../.github/workflows) take the repository from "it works on my laptop" to "every
change is checked, and every merge to `main` deploys itself":

| Workflow | When | What it does | Needs Google Cloud |
|---|---|---|---|
| [checks.yml](../.github/workflows/checks.yml) | Every pull request (and by hand) | Dataform compiles, dbt parses, the Python passes `ruff` | No |
| [deploy-dataform.yml](../.github/workflows/deploy-dataform.yml) | A push to `main` that changes `dataform/`, the deploy script or this workflow (and by hand) | Pushes the Dataform code to the Dataform repository, compiles it, points the schedules at the new code | Yes, without a key |

```
 pull request ──► checks.yml ──► review and merge ──► deploy-dataform.yml ──► Dataform in Google Cloud
                  compile, parse, lint                 sign in (no key), deploy     schedules run the new code
```

## The pull request checks

[checks.yml](../.github/workflows/checks.yml) runs three jobs side by side, none of which touches Google Cloud, so
they also run safely on pull requests from forks:

| Job | Command | Fails when |
|---|---|---|
| Dataform compiles | `npx @dataform/cli@3.0.39 compile` in `dataform/` | A `.sqlx` file has a syntax error, a `ref()` names a table that does not exist, or a config key is wrong |
| dbt parses | `dbt parse --profiles-dir .` in `dbt/` | A model, test or YAML file is invalid, or a `ref()` or `source()` points nowhere |
| Python lint | `ruff check data deploy` | The scripts have an unused import, an undefined name or similar mistakes |

They catch mistakes before review and before anything reaches BigQuery. They do not run the SQL: a query that
compiles but returns wrong numbers is caught by the data quality checks when the pipeline runs (see the main
README).

## The deployment

[deploy-dataform.yml](../.github/workflows/deploy-dataform.yml) runs `python deploy/deploy_dataform.py deploy`. That
command does three things and nothing else:

1. **Push the code.** Writes every file in `dataform/` to a workspace in the Dataform repository, commits it (the
   commit message names the Git commit being deployed, for example `Deploy 41d4700 from GitHub Actions`) and pushes
   it to the Dataform repository's `main` branch.
2. **Compile.** Compiles the code and makes it the `production` release, which the schedules run.
3. **Point the schedules at it.** Updates the `silver-hourly` and `gold-weekly` schedules (and replaces one if what
   it runs changed).

Then it prints the schedules and the last runs. The next scheduled run uses the new code; to run it at once, run
`python deploy/deploy_dataform.py run --project <id>` or start the run from the Dataform page in the console.

`deploy` never creates service accounts, datasets or grants: that is `setup`'s job, run once by a person (see the main
README). Keeping them apart is what lets the CI identity have so few rights.

## How it signs in without a key

The workflow uses [Workload Identity Federation](https://cloud.google.com/iam/docs/workload-identity-federation):
GitHub gives each job a short-lived token that says which repository, branch and environment it runs in; Google
Cloud checks that token and lets the job act as a service account for about an hour. Nothing secret is stored in
GitHub, and nothing can leak and be used later.

```
GitHub Actions job ──OIDC token──► Workload Identity pool github-ml-in-sql ──► acts as dataform-deploy ──► Dataform API
(repo <owner>/<repo>,               provider accepts this repository        Dataform Editor; may act
 environment production)            only                                    as dataform-gift
```

Three locks keep it narrow:

| Lock | Where | Effect |
|---|---|---|
| The provider accepts one repository | `attribute-condition: assertion.repository == '<owner>/<repo>'` | A workflow in any other repository is refused, even with the same pool |
| Only the `production` environment may act as the deploy identity | The `workloadIdentityUser` binding names the token's subject, `repo:<owner>/<repo>:environment:production` (with numeric IDs, `repo:<owner>@<id>/<repo>@<id>:...`, where the repository uses GitHub's immutable subject; the setup asks GitHub which) | A pull request or a workflow without that environment cannot deploy |
| The deploy identity has only what `deploy` needs | `roles/dataform.editor` in the project, `roles/iam.serviceAccountUser` on `dataform-gift` | It cannot read data, change IAM or touch any other service |

The deploy identity, `dataform-deploy`, is not the identity that runs the SQL. The scheduled runs still run as
`dataform-gift`, which can read bronze and write silver and gold; `dataform-deploy` may only ask Dataform to use it.

**Gate each deployment (optional).** Add required reviewers to the `production` environment (repository Settings,
Environments, production): every deployment then waits until a reviewer approves it in GitHub. Required reviewers
need a public repository or a paid GitHub plan.

## One-time setup

You need: the steps in the main README done (`deploy_dataform.py setup` has created the Dataform repository and
`dataform-gift`); `gcloud` signed in as someone who can manage IAM and Workload Identity Federation in the project;
the GitHub CLI (`gh auth login`) signed in with admin rights on your copy of the repository.

```bash
bash deploy/setup_github_ci.sh <your-project-id> <your-github-owner>/<your-repo> [europe-west2]
```

If you set up Google Cloud with Terraform ([terraform/](../terraform), see the main README), the Google Cloud side
already exists: run the commands that `terraform output -raw github_setup` prints instead. They make only the GitHub
side.

[deploy/setup_github_ci.sh](../deploy/setup_github_ci.sh) is safe to run again. It creates, in Google Cloud: the
`dataform-deploy` service account and its two grants, the Workload Identity pool `github-ml-in-sql` and its `github`
provider, and the binding to the `production` environment; and in GitHub: the `production` environment with three
secrets and a variable.

| In the `production` environment | Kind | Example | Used for |
|---|---|---|---|
| `GCP_PROJECT` | Secret | `my-project` | The project to deploy to |
| `GCP_DEPLOY_SA` | Secret | `dataform-deploy@my-project.iam.gserviceaccount.com` | The identity the job acts as |
| `GCP_WIF_PROVIDER` | Secret | `projects/123456789/locations/global/workloadIdentityPools/github-ml-in-sql/providers/github` | Where the job exchanges its token |
| `GCP_LOCATION` | Variable | `europe-west2` | The Dataform region |
| `DATAFORM_SCHEDULES` (optional) | Variable | `off` | Deploy the code without creating or updating the two schedules (`deploy_dataform.py deploy --no-schedules`), for example while Terraform keeps them off |

None of them grants access on its own: Workload Identity Federation checks who the job is, not what it knows. The
three identifiers are secrets only so that GitHub hides them in the job logs, which anyone can read once the
repository is public. The workflow also hides the project number, which appears inside API paths.

Until the setup is done, the deploy workflow starts, prints "Not deployed: the production environment has no
GCP_WIF_PROVIDER" and stops without failing, so a fork or a fresh copy stays green.

## Deploy and watch it

```bash
git switch -c feature/my-change
# edit dataform/definitions/...
git push -u origin feature/my-change
gh pr create --fill                 # checks.yml runs on the pull request
gh pr checks --watch                # wait for the three checks
# merge the pull request on GitHub: deploy-dataform.yml runs on main
gh run watch                        # follow the deployment
```

To deploy without a change (for example after the setup), run the workflow by hand: `gh workflow run deploy-dataform`
or Actions, deploy-dataform, Run workflow.

## Troubleshooting

| Message in the job log | Cause | Fix |
|---|---|---|
| `Not deployed: the production environment has no GCP_WIF_PROVIDER` | The one-time setup has not been run for this repository | Run `deploy/setup_github_ci.sh` |
| `Permission 'iam.serviceAccounts.getAccessToken' denied` | The token's subject does not match the binding: the job is not in the `production` environment, the repository differs, or the repository switched to GitHub's immutable subject (`repo:<owner>@<id>/<repo>@<id>`) after the setup. New bindings can also take a few minutes | Check `environment: production` in the workflow; run the setup again (it reads the subject from `gh api repos/<owner>/<repo>/actions/oidc/customization/sub`) |
| `The given credential is rejected by the attribute condition` | The provider accepts another repository (for example after a rename or a fork) | Run the setup with the new `<owner>/<repo>`, or update the provider's attribute condition |
| `Permission denied ... iam.serviceAccounts.actAs` on `dataform-gift` | The deploy identity may not act as the runs' account | Run the setup again (it grants `roles/iam.serviceAccountUser` on `dataform-gift`) |
| `NOT_FOUND ... repositories/gift-feature-tables` | `deploy_dataform.py setup` has not been run in the project | Run it once, as a person with the rights in the main README |

## Removing it

```bash
gcloud iam workload-identity-pools delete github-ml-in-sql --location global --project <your-project-id>
gcloud iam service-accounts delete dataform-deploy@<your-project-id>.iam.gserviceaccount.com --project <your-project-id>
gh api --method DELETE repos/<owner>/<repo>/environments/production
```

A deleted pool is kept for 30 days and blocks its name until then; the setup script would need another `POOL` name in
that time.
