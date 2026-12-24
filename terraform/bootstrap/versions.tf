# ─────────────────────────────────────────────────────────────────────────────
# Stack: bootstrap  (project: jajji-bootstrap)
#
# The "root of trust". It creates the things every other stack depends on:
#   • the bucket that stores Terraform state for ALL stacks
#   • the two identities CI uses to run Terraform (tf-plan, tf-apply)
#   • the GitHub → Google login (WIF) for the jajji-infra repository
#   • organization-wide security rules (org policies)
#
# WHO RUNS IT: a human (you), from a laptop, with your own Google account.
#   Never CI. CI's identities are CREATED here; if CI could change this stack, a bad
#   pull request could grant itself more power. Keeping it human-only breaks that loop.
#
# HOW OFTEN: once, then rarely (e.g. when you add the staging project).
# ─────────────────────────────────────────────────────────────────────────────

terraform {
  # Terraform CLI version. ">= 1.16, < 2.0" = any 1.x from 1.16 on; a 2.0 could break us.
  required_version = ">= 1.16, < 2.0"

  required_providers {
    google = {
      source = "hashicorp/google"
      # Pin the MAJOR version. Minor updates come in through Dependabot PRs, where you see
      # the plan before merging. .terraform.lock.hcl pins the exact build (with checksums).
      version = ">= 8.12, < 9.0"
    }
  }

  # STATE: Terraform's memory of what it created, stored in the bucket this stack creates.
  # Chicken-and-egg: the very first apply ran with this block commented out (local state),
  # then `terraform init -migrate-state` copied the state here. Rebuilding from zero? Comment
  # it out again for that first apply.
  backend "gcs" {
    bucket = "jajji-autos-tfstate"
    prefix = "bootstrap"
  }
}

provider "google" {
  project = var.bootstrap_project_id
  region  = var.region

  # Bill API calls (quota) to the bootstrap project instead of guessing from your credentials.
  # Needed for org-policy and billing APIs when you run with your own user account.
  user_project_override = true
  billing_project       = var.bootstrap_project_id

  # Labels added to every resource that supports them. Makes cost reports and audits readable.
  default_labels = {
    app        = "jajji"
    managed-by = "terraform"
    stack      = "bootstrap"
  }
}
