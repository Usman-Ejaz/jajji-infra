# ─────────────────────────────────────────────────────────────────────────────
# Stack: production  (project: jajji-autos)
#
# Everything that serves jajjiautos.pk:
#   network.tf    VPC, subnet, firewall (443 from Cloudflare only, SSH from IAP only), static IP
#   vm.tf         the VM, its data disk (MySQL + uploads), daily disk snapshots
#   storage.tf    backup bucket (write-only for the VM)
#   secrets.tf    the empty Secret Manager "box" for the app's .env
#   iam.tf        the VM's identity and the CI deployer's identity
#   monitoring.tf uptime checks + alerts
#
# Staging later = copy this folder to staging/, change terraform.tfvars and the backend prefix.
# ─────────────────────────────────────────────────────────────────────────────

terraform {
  required_version = ">= 1.16, < 2.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.12, < 9.0"
    }
  }

  backend "gcs" {
    bucket = "jajji-autos-tfstate"
    prefix = "production"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone

  default_labels = {
    app        = "jajji"
    env        = "production"
    managed-by = "terraform"
    stack      = "production"
  }
}

# Read the OUTPUTS of the common stack (registry name, app WIF pool) straight from its state.
# Read-only: this stack can never change common's resources through it.
data "terraform_remote_state" "common" {
  backend = "gcs"
  config = {
    bucket = "jajji-autos-tfstate"
    prefix = "common"
  }
}

locals {
  common = data.terraform_remote_state.common.outputs
}
