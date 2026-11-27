# The Google Cloud APIs each project needs. Turning an API on is free; you pay only for what runs.
# disable_on_destroy = false: terraform destroy leaves them on, because other work in the project may use them.

locals {
  test_apis = toset([
    "bigquery.googleapis.com",             # every chapter
    "dataform.googleapis.com",             # Chapter 4: the Dataform repository and its runs
    "iam.googleapis.com",                  # service accounts, Workload Identity Federation
    "iamcredentials.googleapis.com",       # short-lived tokens: Dataform acting as dataform-gift, GitHub acting as dataform-deploy
    "sts.googleapis.com",                  # Chapter 17: exchanges GitHub's token for a Google one
    "cloudresourcemanager.googleapis.com", # project IAM grants
    "aiplatform.googleapis.com",           # Chapter 16: the Vertex AI Model Registry
  ])
  prod_apis = toset([
    "bigquery.googleapis.com",
    "bigquerydatatransfer.googleapis.com", # Chapter 14: the weekly scheduled query
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "cloudresourcemanager.googleapis.com",
  ])
}

resource "google_project_service" "test" {
  for_each           = local.test_apis
  project            = var.test_project
  service            = each.value
  disable_on_destroy = false
}

resource "google_project_service" "prod" {
  for_each           = local.prod_apis
  project            = var.prod_project
  service            = each.value
  disable_on_destroy = false
}

data "google_project" "test" {
  project_id = var.test_project
}

data "google_project" "prod" {
  project_id = var.prod_project
}
