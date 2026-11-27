# What the labs and the GitHub setup need. Show them again at any time with `terraform output`.

output "test_project" {
  description = "The test project ID (TEST in labs/README.md)."
  value       = var.test_project
}

output "prod_project" {
  description = "The prod project ID (PROD in labs/README.md)."
  value       = var.prod_project
}

output "region" {
  description = "Where everything lives."
  value       = var.region
}

output "test_datasets" {
  description = "The datasets in the test project, as project.dataset."
  value       = { for k, d in google_bigquery_dataset.test : k => "${d.project}.${d.dataset_id}" }
}

output "prod_dataset" {
  description = "The prod dataset that holds the promoted model and the weekly list."
  value       = "${google_bigquery_dataset.prod_ml.project}.${google_bigquery_dataset.prod_ml.dataset_id}"
}

output "dataform_repository" {
  description = "The Dataform repository's full name."
  value       = google_dataform_repository.gift.id
}

output "dataform_schedules" {
  description = "The Dataform schedules Terraform made (empty while enable_dataform_schedules = false)."
  value       = keys(google_dataform_repository_workflow_config.schedule)
}

output "dataform_runs_service_account" {
  description = "dataform-gift: the identity the Dataform runs use."
  value       = google_service_account.dataform_gift.email
}

output "dataform_service_agent" {
  description = "Dataform's own agent, allowed to make tokens for dataform-gift."
  value       = local.dataform_service_agent
}

output "scoring_service_account" {
  description = "gift-scoring: the identity the weekly scoring runs as."
  value       = google_service_account.gift_scoring.email
}

output "transfer_service_agent" {
  description = "The BigQuery Data Transfer Service agent, allowed to make tokens for gift-scoring."
  value       = local.dts_agent
}

output "weekly_scoring_query" {
  description = "The scheduled query's full name (null while enable_weekly_scoring = false)."
  value       = one(google_bigquery_data_transfer_config.weekly_scoring[*].name)
}

output "wif_provider" {
  description = "The Workload Identity provider: the GCP_WIF_PROVIDER secret in GitHub."
  value       = one(google_iam_workload_identity_pool_provider.github[*].name)
}

output "deploy_service_account" {
  description = "dataform-deploy: the GCP_DEPLOY_SA secret in GitHub."
  value       = one(google_service_account.dataform_deploy[*].email)
}

output "promote_service_account" {
  description = "gift-promote: the GCP_PROMOTE_SA secret in GitHub (null while enable_promote_ci = false)."
  value       = one(google_service_account.gift_promote[*].email)
}

output "github_subject" {
  description = "The only token subject allowed to act as the CI identities."
  value       = var.enable_github_ci ? local.github_subject : null
}

output "github_setup" {
  description = "Commands that create the GitHub side: the production environment, its secrets and variables."
  value = var.enable_github_ci ? join("\n", compact([
    "gh api --method PUT repos/${var.github_repo}/environments/production",
    "gh secret set GCP_PROJECT --repo ${var.github_repo} --env production --body ${var.test_project}",
    "gh secret set GCP_DEPLOY_SA --repo ${var.github_repo} --env production --body ${google_service_account.dataform_deploy[0].email}",
    "gh secret set GCP_WIF_PROVIDER --repo ${var.github_repo} --env production --body ${google_iam_workload_identity_pool_provider.github[0].name}",
    "gh variable set GCP_LOCATION --repo ${var.github_repo} --env production --body ${var.region}",
    var.enable_dataform_schedules ? "" : "gh variable set DATAFORM_SCHEDULES --repo ${var.github_repo} --env production --body off",
    local.promote_count == 1 ? "gh secret set GCP_PROMOTE_SA --repo ${var.github_repo} --env production --body ${google_service_account.gift_promote[0].email}" : "",
    local.promote_count == 1 ? "gh secret set GCP_PROD_PROJECT --repo ${var.github_repo} --env production --body ${var.prod_project}" : "",
    local.promote_count == 1 ? "gh variable set TEST_TABLE --repo ${var.github_repo} --env production --body ${var.test_project}.gift_ml.lapse_split" : "",
  ])) : null
}
