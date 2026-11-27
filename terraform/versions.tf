# Terraform and provider versions. The google provider is pinned to one major version, so a future major release
# (which may rename or remove arguments) never arrives without you choosing it.
terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
    # Only for google_project_service_identity: it asks Google to create a service's own agent (Dataform, the
    # BigQuery Data Transfer Service) so that we can grant it a role straight away.
    google-beta = {
      source  = "hashicorp/google-beta"
      version = "~> 8.0"
    }
    # A short pause after granting roles to the service agents: IAM takes a minute to apply a new grant.
    time = {
      source  = "hashicorp/time"
      version = "~> 0.13"
    }
  }

  # State is kept in this folder (terraform.tfstate) by default. To keep it in Cloud Storage instead, copy
  # backend.tf.example to backend.tf (see the README, "Keeping the state in Cloud Storage").
}

# Your application-default credentials (gcloud auth application-default login). Every resource names its project,
# so the provider's own project is only a default.
provider "google" {
  project = var.test_project
  region  = var.region
}

provider "google-beta" {
  project = var.test_project
  region  = var.region
}
