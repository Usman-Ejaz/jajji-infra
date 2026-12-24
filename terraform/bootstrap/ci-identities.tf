# ─── The two Terraform identities used by CI ────────────────────────────────
#
#   tf-plan  : READ-ONLY. Used on every pull request to show "what would change".
#              Anyone who can open a PR can make it run, so it must not be able to change
#              anything, not even the state file.
#   tf-apply : CAN CHANGE THINGS. Usable only by a job that a person started by hand
#              ("Run workflow" button) on the main branch. GitHub writes HOW the job started
#              and WHICH branch into the login token, and Google checks it (see the bottom).
#
# This split is the core DevSecOps idea for infrastructure: changing production needs the
# code to be on main AND a person to deliberately press the button.

resource "google_service_account" "tf_plan" {
  project      = var.bootstrap_project_id
  account_id   = "tf-plan"
  display_name = "Terraform plan (CI, read-only)"
  description  = "Runs terraform plan on pull requests in ${var.infra_repository}. Cannot change resources."

  # Terraform runs independent steps in parallel. Without this line it could try to create
  # the account while the IAM API is still being switched on, and Google would refuse.
  depends_on = [google_project_service.bootstrap]
}

resource "google_service_account" "tf_apply" {
  project      = var.bootstrap_project_id
  account_id   = "tf-apply"
  display_name = "Terraform apply (CI)"
  description  = "Runs terraform apply: manual run on main in ${var.infra_repository} only."

  # Terraform runs independent steps in parallel. Without this line it could try to create
  # the account while the IAM API is still being switched on, and Google would refuse.
  depends_on = [google_project_service.bootstrap]
}

# ─── Roles per managed project ──────────────────────────────────────────────
# Roles are bundles of permissions. We grant them per PROJECT, never at the organization,
# so CI can't touch My First Project or anything added later unless we list it.

locals {
  plan_roles = [
    "roles/viewer",                            # read almost everything
    "roles/iam.securityReviewer",              # read IAM policies (plan compares them)
    "roles/serviceusage.serviceUsageConsumer", # call APIs billed to the project
  ]

  # Each role is here because a stack creates that kind of resource. If you add a new
  # resource type and apply fails with "Permission denied", the fix is a role here.
  apply_roles = [
    "roles/viewer",
    "roles/serviceusage.serviceUsageAdmin",  # enable APIs
    "roles/compute.admin",                   # VM, disks, network, firewall
    "roles/iam.serviceAccountAdmin",         # create service accounts
    "roles/iam.serviceAccountUser",          # attach a service account to the VM
    "roles/iam.workloadIdentityPoolAdmin",   # WIF pool for the app repo
    "roles/resourcemanager.projectIamAdmin", # grant roles inside the project (powerful: it can grant itself any role there)
    "roles/secretmanager.admin",             # create the secret "box" (never its value)
    "roles/storage.admin",                   # backup bucket
    "roles/artifactregistry.admin",          # image registry
    "roles/monitoring.admin",                # uptime checks, alerts, notification channels
    "roles/iap.admin",                       # who may tunnel SSH through IAP
  ]

  plan_grants = {
    for pair in setproduct(var.managed_project_ids, local.plan_roles) :
    "${pair[0]}/${pair[1]}" => { project = pair[0], role = pair[1] }
  }
  apply_grants = {
    for pair in setproduct(var.managed_project_ids, local.apply_roles) :
    "${pair[0]}/${pair[1]}" => { project = pair[0], role = pair[1] }
  }
}

# "_member" ADDS one grant and leaves the rest of the project's IAM alone.
# (Avoid google_project_iam_policy / _binding: they REPLACE grants and can lock you out.)
resource "google_project_iam_member" "tf_plan" {
  for_each = local.plan_grants

  project = each.value.project
  role    = each.value.role
  member  = "serviceAccount:${google_service_account.tf_plan.email}"
}

resource "google_project_iam_member" "tf_apply" {
  for_each = local.apply_grants

  project = each.value.project
  role    = each.value.role
  member  = "serviceAccount:${google_service_account.tf_apply.email}"
}

# ─── State bucket access ────────────────────────────────────────────────────
# tf-plan can READ state but not write it. A PR that edits the workflow to run
# "terraform apply" with tf-plan would fail here (and at every resource).
# Side effect: plan runs with -lock=false (taking a lock means writing a file).

resource "google_storage_bucket_iam_member" "tf_plan_state" {
  bucket = google_storage_bucket.tfstate.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.tf_plan.email}"
}

resource "google_storage_bucket_iam_member" "tf_apply_state" {
  bucket = google_storage_bucket.tfstate.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.tf_apply.email}"
}

# Both identities live in the bootstrap project, and API calls are billed (quota) there.
resource "google_project_iam_member" "ci_quota" {
  for_each = {
    plan  = google_service_account.tf_plan.email
    apply = google_service_account.tf_apply.email
  }

  project = var.bootstrap_project_id
  role    = "roles/serviceusage.serviceUsageConsumer"
  member  = "serviceAccount:${each.value}"
}

# ─── Billing (budgets) ──────────────────────────────────────────────────────
# Budgets live on the billing account, not in a project, so they need their own grants.

resource "google_billing_account_iam_member" "tf_plan" {
  count = var.manage_billing_iam ? 1 : 0

  billing_account_id = var.billing_account
  role               = "roles/billing.viewer"
  member             = "serviceAccount:${google_service_account.tf_plan.email}"
}

resource "google_billing_account_iam_member" "tf_apply" {
  count = var.manage_billing_iam ? 1 : 0

  billing_account_id = var.billing_account
  role               = "roles/billing.costsManager" # manage budgets; cannot change payment or link projects
  member             = "serviceAccount:${google_service_account.tf_apply.email}"
}

# ─── GitHub login (WIF) for the infra repo ──────────────────────────────────

module "infra_wif" {
  source = "../modules/github-wif"

  project_id   = var.bootstrap_project_id
  pool_id      = "github-infra"
  display_name = "GitHub: jajji-infra"
  repositories = [var.infra_repository]

  depends_on = [google_project_service.bootstrap]
}

# tf-plan: any job in the infra repo (pull requests run on PR branches).
resource "google_service_account_iam_member" "tf_plan_wif" {
  service_account_id = google_service_account.tf_plan.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "${module.infra_wif.repository_principal_prefix}${var.infra_repository}"
}

# tf-apply: ONLY a job started by hand ("workflow_dispatch") on main.
# A push, a pull request, the weekly schedule, or a manual run on another branch all produce
# a different event_ref, and Google refuses them. The pool itself only accepts this repo.
#
# If you upgrade to GitHub Team later, you can switch to a protected environment with
# required reviewers: member = "${module.infra_wif.principal_prefix}repo:${var.infra_repository}:environment:production"
resource "google_service_account_iam_member" "tf_apply_wif" {
  service_account_id = google_service_account.tf_apply.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "${module.infra_wif.event_ref_principal_prefix}workflow_dispatch:refs/heads/main"
}
