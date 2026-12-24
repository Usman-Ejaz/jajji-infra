# ─────────────────────────────────────────────────────────────────────────────
# Stack: common  (project: jajji-common)
#
# Things SHARED by every environment (production today, staging later):
#   • Artifact Registry: the private store for our Docker images. Built once, used by all
#     environments, so staging tests exactly the bytes production will run.
#   • GitHub → Google login (WIF) for the jajji-platform repo + the image-pusher identity.
#   • The monthly budget alert for the whole Jajji billing.
#
# WHO RUNS IT: CI (tf-plan on PRs, tf-apply on a manual run on main). Locally only for plan.
# ─────────────────────────────────────────────────────────────────────────────

terraform {
  required_version = ">= 1.16, < 2.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.12, < 9.0"
    }
  }

  # Each stack keeps its state under its own "folder" (prefix) in the shared bucket.
  # A backend block cannot use variables: Terraform reads it before anything else.
  backend "gcs" {
    bucket = "jajji-autos-tfstate"
    prefix = "common"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region

  # Budgets are billing-account resources; Google needs to know which project's API quota
  # to use for them. We say: this one.
  user_project_override = true
  billing_project       = var.project_id

  default_labels = {
    app        = "jajji"
    managed-by = "terraform"
    stack      = "common"
  }
}
