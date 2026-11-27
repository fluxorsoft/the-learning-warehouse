#!/usr/bin/env bash
# One-time setup so .github/workflows/deploy-dataform.yml can deploy to your project, with no key stored in GitHub.
#
#   bash deploy/setup_github_ci.sh <project-id> <github-owner/repo> [location]
#
# Run it after `python deploy/deploy_dataform.py setup` (the Dataform repository and the dataform-gift service
# account must exist). Needs gcloud signed in with permission to manage IAM and Workload Identity Federation, and
# the GitHub CLI (gh) signed in with admin rights on the repository. Safe to run again.
#
# It creates:
#   - a service account, dataform-deploy, that GitHub Actions acts as: Dataform Editor in the project, and allowed to
#     act as dataform-gift (Dataform compiles and schedules runs as that account). Nothing else: it cannot read data,
#     change IAM or touch other services.
#   - a Workload Identity pool (github-ml-in-sql) with a GitHub provider that accepts tokens from this repository only
#   - a binding that lets only jobs in the repository's "production" environment use dataform-deploy
#   - the GitHub environment "production" with the secrets and the variable the workflow reads
set -euo pipefail

PROJECT=${1:?usage: setup_github_ci.sh <project-id> <github-owner/repo> [location]}
REPO=${2:?usage: setup_github_ci.sh <project-id> <github-owner/repo> [location]}
LOCATION=${3:-europe-west2}
POOL=github-ml-in-sql
PROVIDER=github
DEPLOY_SA=dataform-deploy@${PROJECT}.iam.gserviceaccount.com
RUNS_SA=dataform-gift@${PROJECT}.iam.gserviceaccount.com
NUMBER=$(gcloud projects describe "$PROJECT" --format='value(projectNumber)')
# The subject GitHub puts in this repository's tokens: repo:<owner>/<repo> by default, or with numeric IDs
# (repo:<owner>@<id>/<repo>@<id>) where the repository uses GitHub's immutable subject. Ask GitHub, do not guess.
SUB_PREFIX=$(gh api "repos/${REPO}/actions/oidc/customization/sub" --jq '.sub_claim_prefix // empty' 2>/dev/null || true)
SUB_PREFIX=${SUB_PREFIX:-repo:${REPO}}

echo "== the deploy identity: $DEPLOY_SA"
gcloud iam service-accounts describe "$DEPLOY_SA" --project "$PROJECT" >/dev/null 2>&1 ||
  gcloud iam service-accounts create dataform-deploy --project "$PROJECT" \
    --display-name "GitHub Actions: deploys the Dataform project"
gcloud projects add-iam-policy-binding "$PROJECT" --member "serviceAccount:$DEPLOY_SA" \
  --role roles/dataform.editor --condition None --quiet >/dev/null
gcloud iam service-accounts add-iam-policy-binding "$RUNS_SA" --project "$PROJECT" \
  --member "serviceAccount:$DEPLOY_SA" --role roles/iam.serviceAccountUser --quiet >/dev/null

echo "== the Workload Identity pool and its GitHub provider (this repository only)"
gcloud iam workload-identity-pools describe "$POOL" --project "$PROJECT" --location global >/dev/null 2>&1 ||
  gcloud iam workload-identity-pools create "$POOL" --project "$PROJECT" --location global \
    --display-name "GitHub Actions for ml-in-sql"
gcloud iam workload-identity-pools providers describe "$PROVIDER" --project "$PROJECT" --location global \
  --workload-identity-pool "$POOL" >/dev/null 2>&1 ||
  gcloud iam workload-identity-pools providers create-oidc "$PROVIDER" --project "$PROJECT" --location global \
    --workload-identity-pool "$POOL" --display-name "GitHub" \
    --issuer-uri "https://token.actions.githubusercontent.com" \
    --attribute-mapping "google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.environment=assertion.environment" \
    --attribute-condition "assertion.repository == '${REPO}'"

echo "== only jobs in the production environment may act as the deploy identity (subject ${SUB_PREFIX}:environment:production)"
gcloud iam service-accounts add-iam-policy-binding "$DEPLOY_SA" --project "$PROJECT" \
  --role roles/iam.workloadIdentityUser --quiet >/dev/null \
  --member "principal://iam.googleapis.com/projects/${NUMBER}/locations/global/workloadIdentityPools/${POOL}/subject/${SUB_PREFIX}:environment:production"

echo "== the GitHub environment, its secrets and its variable"
# The identifiers are secrets so that GitHub hides them in the logs (public in a public repository); none of them
# grants access on its own.
gh api --method PUT "repos/${REPO}/environments/production" >/dev/null
gh secret set GCP_PROJECT --repo "$REPO" --env production --body "$PROJECT"
gh secret set GCP_DEPLOY_SA --repo "$REPO" --env production --body "$DEPLOY_SA"
gh secret set GCP_WIF_PROVIDER --repo "$REPO" --env production \
  --body "projects/${NUMBER}/locations/global/workloadIdentityPools/${POOL}/providers/${PROVIDER}"
gh variable set GCP_LOCATION --repo "$REPO" --env production --body "$LOCATION"
for old in GCP_PROJECT GCP_DEPLOY_SA GCP_WIF_PROVIDER; do   # earlier versions of this script set variables
  gh variable delete "$old" --repo "$REPO" --env production >/dev/null 2>&1 || true
done

echo "done. Optional: add required reviewers to the production environment (repository Settings, Environments)."
