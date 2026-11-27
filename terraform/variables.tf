# What you set. Only test_project and prod_project are required; copy terraform.tfvars.example to terraform.tfvars.

variable "test_project" {
  description = "The test project: bronze, silver, gold, the Dataform repository, training and the GitHub sign-in (Chapters 1 to 12, 15 to 17)."
  type        = string
}

variable "prod_project" {
  description = "The prod project: the promoted model, the approvals record and the weekly at-risk list (Chapters 13 and 14)."
  type        = string
}

variable "region" {
  description = "Where every dataset, the Dataform repository and the scheduled query live. Both projects must use the same one: BigQuery cannot join tables in different locations."
  type        = string
  default     = "europe-west2"
}

variable "github_repo" {
  description = "Your copy of the repository on GitHub, as owner/name. Only workflows in this repository may sign in."
  type        = string
  default     = "fluxorsoft/the-learning-warehouse"

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repo))
    error_message = "github_repo must look like owner/name."
  }
}

variable "github_subject_prefix" {
  description = "The start of the subject GitHub puts in this repository's tokens. Leave empty for the default, repo:<owner>/<name>. If your repository uses GitHub's immutable subject, set it to what `gh api repos/<owner>/<name>/actions/oidc/customization/sub` shows as sub_claim_prefix (it looks like repo:<owner>@<id>/<name>@<id>)."
  type        = string
  default     = ""
}

variable "wif_pool_id" {
  description = "The Workload Identity pool's ID. A deleted pool blocks its ID for 30 days, so change this if you remove and recreate it within that time."
  type        = string
  default     = "github-ml-in-sql"
}

variable "enable_github_ci" {
  description = "Create the keyless sign-in for GitHub Actions (Chapter 17): the Workload Identity pool and provider, and the dataform-deploy service account."
  type        = bool
  default     = true
}

variable "deploy_service_account_id" {
  description = "The ID of the service account the deploy-dataform workflow acts as. If an account with this ID already exists, Terraform adopts it (and terraform destroy would delete it), so pick another ID if something else uses that account."
  type        = string
  default     = "dataform-deploy"
}

variable "enable_promote_ci" {
  description = "Also create gift-promote, the identity the promote-model workflow acts as (Chapter 17). Off by default: the book promotes from your own login first."
  type        = bool
  default     = false
}

variable "enable_dataform_schedules" {
  description = "Create the two Dataform schedules, silver-hourly and gold-weekly. Off by default: they run (and cost a little) every hour whether you are reading or not. Turn on in Chapter 4 when the book asks."
  type        = bool
  default     = false
}

variable "enable_weekly_scoring" {
  description = "Create the scheduled query 'weekly lapse scoring' in prod (Chapter 14). Off by default: it fails until a model has been promoted to prod (Chapter 13)."
  type        = bool
  default     = false
}

variable "enable_dbt_datasets" {
  description = "Create the datasets dbt writes to (gift_dbt_silver, gift_dbt_gold, gift_dbt_tests). dbt creates them itself if they are missing; Terraform creates them so that tear-down removes them too."
  type        = bool
  default     = true
}

variable "dataform_time_zone" {
  description = "The time zone the Dataform schedules use."
  type        = string
  default     = "Europe/London"
}

variable "delete_tables_on_destroy" {
  description = "Let terraform destroy delete datasets that still hold tables. Off by default, so a destroy cannot throw away your work by accident; set it to true just before you tear everything down."
  type        = bool
  default     = false
}
