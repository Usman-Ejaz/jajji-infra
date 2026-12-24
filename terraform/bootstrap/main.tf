# ─── APIs ────────────────────────────────────────────────────────────────────
# Google Cloud turns most services off in a new project. Each "google_project_service"
# switches one on. disable_on_destroy = false: if this code is ever removed, Terraform
# leaves the API on rather than breaking whatever still uses it.

locals {
  bootstrap_apis = [
    "cloudbilling.googleapis.com",         # link/read billing
    "billingbudgets.googleapis.com",       # budgets (created by the common stack, quota billed here)
    "cloudresourcemanager.googleapis.com", # projects, IAM policies
    "iam.googleapis.com",                  # service accounts, WIF pools
    "iamcredentials.googleapis.com",       # short-lived tokens for service accounts (used by WIF)
    "orgpolicy.googleapis.com",            # organization policies
    "serviceusage.googleapis.com",         # turning APIs on and off
    "storage.googleapis.com",              # the state bucket
    "sts.googleapis.com",                  # Security Token Service: swaps GitHub token for Google token
  ]

  # Every managed project needs these two before CI's Terraform can turn on anything else there.
  base_apis_per_project = ["cloudresourcemanager.googleapis.com", "serviceusage.googleapis.com"]

  # setproduct makes every (project, api) pair; for_each then needs a map with string keys.
  managed_project_apis = {
    for pair in setproduct(var.managed_project_ids, local.base_apis_per_project) :
    "${pair[0]}/${pair[1]}" => { project = pair[0], api = pair[1] }
  }
}

resource "google_project_service" "bootstrap" {
  for_each = toset(local.bootstrap_apis)

  project            = var.bootstrap_project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_project_service" "managed_base" {
  for_each = local.managed_project_apis

  project            = each.value.project
  service            = each.value.api
  disable_on_destroy = false
}

# ─── Terraform state bucket ─────────────────────────────────────────────────
# State maps "code" ↔ "real resources". Lose it and Terraform forgets what it owns;
# corrupt it and the next apply can do damage. So this bucket gets the most protection.

resource "google_storage_bucket" "tfstate" {
  project  = var.bootstrap_project_id
  name     = var.state_bucket_name
  location = upper(var.region)

  # Permissions only through IAM (no per-file ACLs: they are easy to get wrong).
  uniform_bucket_level_access = true
  # Nothing in this bucket can ever be made public, even by mistake.
  public_access_prevention = "enforced"

  # Every write keeps the previous version. A broken state can be rolled back:
  #   gcloud storage ls -a gs://jajji-autos-tfstate/production/
  versioning {
    enabled = true
  }

  # Keep the last 20 old versions per file; older ones are deleted (they cost money).
  lifecycle_rule {
    condition {
      num_newer_versions = 20
      with_state         = "ARCHIVED"
    }
    action {
      type = "Delete"
    }
  }

  # Terraform refuses to destroy this bucket even if the code says so. To really delete
  # it you must first remove this line: a deliberate, reviewed act.
  lifecycle {
    prevent_destroy = true
  }

  depends_on = [google_project_service.bootstrap]
}
