# The prod project: gift_ml for the promoted model, the approvals record and the weekly list, and the identity the
# weekly scoring runs as. The same as `python deploy/schedule_scoring.py` creates (Chapters 13 and 14).

locals {
  gift_scoring = google_service_account.gift_scoring.email
  dts_agent    = "service-${data.google_project.prod.number}@gcp-sa-bigquerydatatransfer.iam.gserviceaccount.com"
}

resource "google_bigquery_dataset" "prod_ml" {
  project                    = var.prod_project
  dataset_id                 = "gift_ml"
  location                   = var.region
  description                = "Prod: the promoted model (lapse_risk), model_approvals and weekly_at_risk"
  delete_contents_on_destroy = var.delete_tables_on_destroy
  labels = {
    layer    = "ml"
    tutorial = "feature-tables"
  }

  depends_on = [google_project_service.prod]
}

# The identity the weekly scoring runs as: it may run jobs in prod (and pay for them there), write prod gift_ml and
# read the gold features in test. Nothing else.
resource "google_service_account" "gift_scoring" {
  project                      = var.prod_project
  account_id                   = "gift-scoring"
  display_name                 = "Weekly lapse scoring"
  create_ignore_already_exists = true

  depends_on = [google_project_service.prod]
}

resource "google_project_iam_member" "gift_scoring_job_user" {
  project = var.prod_project
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${local.gift_scoring}"
}

resource "google_bigquery_dataset_iam_member" "gift_scoring_prod_ml" {
  project    = var.prod_project
  dataset_id = google_bigquery_dataset.prod_ml.dataset_id
  role       = "roles/bigquery.dataEditor" # WRITER
  member     = "serviceAccount:${local.gift_scoring}"
}

resource "google_bigquery_dataset_iam_member" "gift_scoring_test_gold" {
  project    = var.test_project
  dataset_id = google_bigquery_dataset.test["gift_gold"].dataset_id
  role       = "roles/bigquery.dataViewer" # READER
  member     = "serviceAccount:${local.gift_scoring}"
}

# The Data Transfer Service's own agent, and its right to make tokens for gift-scoring. New projects do not get this
# automatically: without it the run fails with "The transfer user is not valid" or a token error.
resource "google_project_service_identity" "dts" {
  provider = google-beta
  project  = var.prod_project
  service  = "bigquerydatatransfer.googleapis.com"

  depends_on = [google_project_service.prod]
}

resource "google_service_account_iam_member" "dts_agent_token_creator" {
  service_account_id = google_service_account.gift_scoring.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "serviceAccount:${local.dts_agent}"

  depends_on = [google_project_service_identity.dts]
}

resource "time_sleep" "scoring_grants" {
  count           = var.enable_weekly_scoring ? 1 : 0
  create_duration = "60s"

  depends_on = [
    google_service_account_iam_member.dts_agent_token_creator,
    google_project_iam_member.gift_scoring_job_user,
    google_bigquery_dataset_iam_member.gift_scoring_prod_ml,
    google_bigquery_dataset_iam_member.gift_scoring_test_gold,
  ]
}

# The scheduled query: labs/ch14/score.sql every Monday at 06:00 UTC, after gold-weekly has built the week's
# features. The file names the book's test project; this points it at yours, as schedule_scoring.py does.
resource "google_bigquery_data_transfer_config" "weekly_scoring" {
  count                = var.enable_weekly_scoring ? 1 : 0
  project              = var.prod_project
  location             = var.region
  display_name         = "weekly lapse scoring"
  data_source_id       = "scheduled_query"
  schedule             = "every monday 06:00"
  service_account_name = local.gift_scoring

  params = {
    query = replace(file("${path.module}/../labs/ch14/score.sql"), "pw-ebook.", "${var.test_project}.")
  }

  depends_on = [time_sleep.scoring_grants]
}
