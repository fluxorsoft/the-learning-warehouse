# Keyless sign-in for GitHub Actions (Chapter 17): the same as deploy/setup_github_ci.sh creates in Google Cloud.
# The GitHub side (the production environment and its secrets) is printed as commands in the output github_setup.

locals {
  github_subject = "${coalesce(var.github_subject_prefix, "repo:${var.github_repo}")}:environment:production"
  ci_count       = var.enable_github_ci ? 1 : 0
  promote_count  = var.enable_github_ci && var.enable_promote_ci ? 1 : 0
  # Only a token whose subject names this repository AND its production environment may act as a CI identity.
  production_principal = var.enable_github_ci ? "principal://iam.googleapis.com/${google_iam_workload_identity_pool.github[0].name}/subject/${local.github_subject}" : ""
}

resource "google_iam_workload_identity_pool" "github" {
  count                     = local.ci_count
  project                   = var.test_project
  workload_identity_pool_id = var.wif_pool_id
  display_name              = "GitHub Actions for ml-in-sql"

  depends_on = [google_project_service.test]
}

# Lock 1: the provider accepts tokens from one repository only.
resource "google_iam_workload_identity_pool_provider" "github" {
  count                              = local.ci_count
  project                            = var.test_project
  workload_identity_pool_id          = google_iam_workload_identity_pool.github[0].workload_identity_pool_id
  workload_identity_pool_provider_id = "github"
  display_name                       = "GitHub"
  attribute_condition                = "assertion.repository == '${var.github_repo}'"
  attribute_mapping = {
    "google.subject"        = "assertion.sub"
    "attribute.repository"  = "assertion.repository"
    "attribute.environment" = "assertion.environment"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# The identity the deploy-dataform workflow acts as. Lock 3: it has only what `deploy_dataform.py deploy` needs.
resource "google_service_account" "dataform_deploy" {
  count                        = local.ci_count
  project                      = var.test_project
  account_id                   = var.deploy_service_account_id
  display_name                 = "GitHub Actions: deploys the Dataform project"
  create_ignore_already_exists = true

  depends_on = [google_project_service.test]
}

resource "google_project_iam_member" "dataform_deploy_editor" {
  count   = local.ci_count
  project = var.test_project
  role    = "roles/dataform.editor"
  member  = "serviceAccount:${google_service_account.dataform_deploy[0].email}"
}

# It may ask Dataform to run as dataform-gift (the schedules name that account), and nothing more.
resource "google_service_account_iam_member" "dataform_deploy_acts_as_gift" {
  count              = local.ci_count
  service_account_id = google_service_account.dataform_gift.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.dataform_deploy[0].email}"
}

# Lock 2: only jobs in the repository's production environment may act as dataform-deploy.
resource "google_service_account_iam_member" "dataform_deploy_wif" {
  count              = local.ci_count
  service_account_id = google_service_account.dataform_deploy[0].name
  role               = "roles/iam.workloadIdentityUser"
  member             = local.production_principal
}

# Optional: the identity the promote-model workflow acts as (enable_promote_ci = true). It runs the gate and the copy
# in prod, so it may run jobs in prod, write prod gift_ml and read the candidate and the test rows in test gift_ml.
resource "google_service_account" "gift_promote" {
  count                        = local.promote_count
  project                      = var.prod_project
  account_id                   = "gift-promote"
  display_name                 = "GitHub Actions: promotes a model to prod"
  create_ignore_already_exists = true

  depends_on = [google_project_service.prod]
}

resource "google_project_iam_member" "gift_promote_job_user" {
  count   = local.promote_count
  project = var.prod_project
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.gift_promote[0].email}"
}

resource "google_bigquery_dataset_iam_member" "gift_promote_prod_ml" {
  count      = local.promote_count
  project    = var.prod_project
  dataset_id = google_bigquery_dataset.prod_ml.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = "serviceAccount:${google_service_account.gift_promote[0].email}"
}

resource "google_bigquery_dataset_iam_member" "gift_promote_test_ml" {
  count      = local.promote_count
  project    = var.test_project
  dataset_id = google_bigquery_dataset.test["gift_ml"].dataset_id
  role       = "roles/bigquery.dataViewer"
  member     = "serviceAccount:${google_service_account.gift_promote[0].email}"
}

resource "google_service_account_iam_member" "gift_promote_wif" {
  count              = local.promote_count
  service_account_id = google_service_account.gift_promote[0].name
  role               = "roles/iam.workloadIdentityUser"
  member             = local.production_principal
}
