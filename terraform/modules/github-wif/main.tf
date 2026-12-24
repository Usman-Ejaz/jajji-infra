# ─────────────────────────────────────────────────────────────────────────────
# Module: github-wif
#
# WHAT: lets GitHub Actions log in to Google Cloud WITHOUT a stored key.
#
# HOW IT WORKS (Workload Identity Federation, "WIF"):
#   1. A GitHub job asks GitHub for a short-lived signed token (an "OIDC token"). The token
#      says who the job is, e.g. "repo Usman-Ejaz/jajji-platform, branch main".
#   2. The job hands that token to Google's Security Token Service (STS).
#   3. Google checks the signature against GitHub's public keys (the "issuer" below) and
#      checks our "attribute_condition". If both pass, it returns a Google token valid for 1 hour.
#   4. The job uses that token to act as ONE service account, but only if we granted that
#      exact GitHub identity "roles/iam.workloadIdentityUser" on that service account.
#
# WHY NOT A JSON KEY: a key file never expires. If it leaks (logs, laptop, fork) an attacker
# has your cloud until someone notices. A WIF token expires in an hour and can only be minted
# by a job running inside OUR repository. Our org policy also forbids creating keys at all.
#
# This is a MODULE: a reusable block. We call it twice:
#   bootstrap/ → pool for the jajji-infra repo (Terraform CI)
#   common/    → pool for the jajji-platform repo (build and deploy CI)
# ─────────────────────────────────────────────────────────────────────────────

# The "pool" is a container for outside identities (here: GitHub jobs).
resource "google_iam_workload_identity_pool" "this" {
  project                   = var.project_id
  workload_identity_pool_id = var.pool_id
  display_name              = var.display_name
  description               = "GitHub Actions identities for: ${join(", ", var.repositories)}"
}

# The "provider" says WHO we trust (GitHub's token issuer) and WHAT we accept.
resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.this.workload_identity_pool_id
  workload_identity_pool_provider_id = "github"
  display_name                       = "GitHub Actions"

  # Copy claims from GitHub's token into Google attributes we can match on later.
  #   google.subject       → e.g. "repo:Usman-Ejaz/jajji-platform:ref:refs/heads/main"
  #   attribute.repository → e.g. "Usman-Ejaz/jajji-platform"
  #   attribute.event_ref  → e.g. "workflow_dispatch:refs/heads/main"
  #       = HOW the job was started + WHICH branch. Lets us say "only a manual run on main"
  #       (GitHub Free has no environment approvals, so this is our gate; see the guide §6).
  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
    "attribute.ref"        = "assertion.ref"
    "attribute.event_ref"  = "assertion.event_name + ':' + assertion.ref"
  }

  # !!! THE MOST IMPORTANT LINE IN THIS FILE !!!
  # Every GitHub repository in the world can get a token from the same GitHub issuer.
  # Without this condition, ANY public repo could log in to our pool. We only accept
  # tokens from our own repositories.
  attribute_condition = "assertion.repository in [${join(", ", [for r in var.repositories : "'${r}'"])}]"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}
