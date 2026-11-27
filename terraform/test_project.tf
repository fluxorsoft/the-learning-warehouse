# The test project: the medallion datasets, the Dataform repository and the identity its runs use.
# The same as `python deploy/deploy_dataform.py setup` and `python data/load_bronze.py` create (Chapters 3 and 4),
# plus gift_ml (Chapter 7) and the dbt datasets (Chapter 5), without loading data or pushing code.

locals {
  dataform_repository = "gift-feature-tables"

  # dataset: (layer, description, role for dataform-gift: WRITER, READER or none)
  test_datasets = merge(
    {
      gift_bronze     = { layer = "bronze", dataform = "READER", description = "Bronze: append-only, every change as it arrived (tutorial data)" }
      gift_silver     = { layer = "silver", dataform = "WRITER", description = "Silver: clean history, one row per real change (Dataform)" }
      gift_gold       = { layer = "gold", dataform = "WRITER", description = "Gold: weekly feature tables, one row per customer per Monday (Dataform)" }
      gift_assertions = { layer = "assertions", dataform = "WRITER", description = "Dataform's data quality checks: a row here is a failed rule" }
      gift_ml         = { layer = "ml", dataform = "", description = "Training tables, models and predictions in test (Chapters 7 to 16)" }
    },
    var.enable_dbt_datasets ? {
      gift_dbt_silver = { layer = "silver", dataform = "", description = "Silver built by dbt (Chapter 5)" }
      gift_dbt_gold   = { layer = "gold", dataform = "", description = "Gold built by dbt (Chapter 5)" }
      gift_dbt_tests  = { layer = "tests", dataform = "", description = "dbt's failed test rows, when a test stores its failures" }
    } : {}
  )

  # BigQuery's basic dataset roles, as the scripts grant them (WRITER = BigQuery Data Editor, READER = Data Viewer).
  dataset_role = {
    WRITER = "roles/bigquery.dataEditor"
    READER = "roles/bigquery.dataViewer"
  }

  dataform_gift          = google_service_account.dataform_gift.email
  dataform_service_agent = "service-${data.google_project.test.number}@gcp-sa-dataform.iam.gserviceaccount.com"
}

resource "google_bigquery_dataset" "test" {
  for_each                   = local.test_datasets
  project                    = var.test_project
  dataset_id                 = each.key
  location                   = var.region
  description                = each.value.description
  delete_contents_on_destroy = var.delete_tables_on_destroy
  labels = each.key == "gift_bronze" ? {
    layer    = "bronze" # as data/load_bronze.py labels it
    tutorial = "feature-tables"
    } : {
    layer    = each.value.layer
    tutorial = "feature-tables"
  }

  depends_on = [google_project_service.test]
}

# The identity Dataform's runs use: it may run BigQuery jobs, read bronze and write silver, gold and assertions.
# Nothing project-wide beyond running jobs.
resource "google_service_account" "dataform_gift" {
  project                      = var.test_project
  account_id                   = "dataform-gift"
  display_name                 = "Dataform runs of the feature-tables tutorial"
  create_ignore_already_exists = true # adopts the account deploy_dataform.py setup made, if there is one

  depends_on = [google_project_service.test]
}

resource "google_project_iam_member" "dataform_gift_job_user" {
  project = var.test_project
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${local.dataform_gift}"
}

resource "google_bigquery_dataset_iam_member" "dataform_gift" {
  for_each   = { for k, v in local.test_datasets : k => v if v.dataform != "" }
  project    = var.test_project
  dataset_id = google_bigquery_dataset.test[each.key].dataset_id
  role       = local.dataset_role[each.value.dataform]
  member     = "serviceAccount:${local.dataform_gift}"
}

# Dataform's own service agent exists only once something asks for it; this asks.
resource "google_project_service_identity" "dataform" {
  provider = google-beta
  project  = var.test_project
  service  = "dataform.googleapis.com"

  depends_on = [google_project_service.test]
}

# The Dataform service agent may make short-lived tokens for dataform-gift: that is how a run "acts as" the account.
resource "google_service_account_iam_member" "dataform_agent_token_creator" {
  service_account_id = google_service_account.dataform_gift.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "serviceAccount:${local.dataform_service_agent}"

  depends_on = [google_project_service_identity.dataform]
}

# The repository. It has no Git remote: deploy/deploy_dataform.py pushes the code in dataform/ into it.
resource "google_dataform_repository" "gift" {
  project         = var.test_project
  region          = var.region
  name            = local.dataform_repository
  service_account = local.dataform_gift
  deletion_policy = "FORCE" # destroy also removes the workspace the deploy script made

  depends_on = [google_service_account_iam_member.dataform_agent_token_creator]
}

# The release configuration the schedules run. deploy_dataform.py compiles the code after every push and stores the
# result here; a repository without a Git remote cannot compile on a timer, so there is no cron_schedule.
resource "google_dataform_repository_release_config" "production" {
  project       = var.test_project
  region        = var.region
  repository    = google_dataform_repository.gift.name
  name          = "production"
  git_commitish = "main"
}

# IAM can take a minute or two to apply a new grant. Wait before anything that runs as dataform-gift.
resource "time_sleep" "dataform_grants" {
  count           = var.enable_dataform_schedules ? 1 : 0
  create_duration = "60s"

  depends_on = [
    google_service_account_iam_member.dataform_agent_token_creator,
    google_project_iam_member.dataform_gift_job_user,
    google_bigquery_dataset_iam_member.dataform_gift,
  ]
}

locals {
  dataform_schedules = {
    silver-hourly = { cron = "15 * * * *", tags = ["silver"] } # bronze to silver every hour
    gold-weekly   = { cron = "0 4 * * 1", tags = ["gold"] }    # the weekly feature snapshot, Mondays 04:00
  }
}

# The two schedules (workflow configurations), only when enable_dataform_schedules = true.
resource "google_dataform_repository_workflow_config" "schedule" {
  for_each       = var.enable_dataform_schedules ? local.dataform_schedules : {}
  project        = var.test_project
  region         = var.region
  repository     = google_dataform_repository.gift.name
  name           = each.key
  release_config = google_dataform_repository_release_config.production.id
  cron_schedule  = each.value.cron
  time_zone      = var.dataform_time_zone

  invocation_config {
    included_tags                    = each.value.tags
    transitive_dependencies_included = false
    service_account                  = local.dataform_gift
  }

  depends_on = [time_sleep.dataform_grants]
}
