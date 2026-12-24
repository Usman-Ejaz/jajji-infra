resource "google_project_service" "apis" {
  for_each = toset([
    "artifactregistry.googleapis.com",
    "billingbudgets.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "monitoring.googleapis.com",
    "sts.googleapis.com",
  ])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# ─── Artifact Registry: our private Docker image store ──────────────────────
# Image path:  me-central1-docker.pkg.dev/jajji-common/jajji/<image>:<git-sha>

resource "google_artifact_registry_repository" "images" {
  project       = var.project_id
  location      = var.region
  repository_id = "jajji"
  format        = "DOCKER"
  description   = "Jajji application images (app, ssr, admin), pushed by CI from ${var.app_repository}."

  docker_config {
    # A tag, once pushed, can never point at different bytes. "app:3f2a1c9" always means the
    # same image, so what you tested is what runs, and an attacker with push access can't
    # quietly replace a tag that production already uses.
    immutable_tags = true
  }

  # Cleanup keeps storage cost flat. KEEP always wins over DELETE.
  cleanup_policy_dry_run = false

  cleanup_policies {
    id     = "keep-newest"
    action = "KEEP"
    most_recent_versions {
      keep_count = var.images_to_keep
    }
  }

  cleanup_policies {
    id     = "delete-older-than-30-days"
    action = "DELETE"
    condition {
      tag_state  = "ANY"
      older_than = "2592000s" # 30 days
    }
  }

  depends_on = [google_project_service.apis]
}

# ─── GitHub login for the APP repository ────────────────────────────────────

module "app_wif" {
  source = "../modules/github-wif"

  project_id   = var.project_id
  pool_id      = "github-app"
  display_name = "GitHub: jajji-platform"
  repositories = [var.app_repository]

  depends_on = [google_project_service.apis]
}

# Identity that CI uses to PUSH images. It can do nothing else.
resource "google_service_account" "image_pusher" {
  project      = var.project_id
  account_id   = "ci-image-pusher"
  display_name = "CI image pusher"
  description  = "Pushes images to Artifact Registry from ${var.app_repository} (main branch only)."

  # Nothing above references the API resource, so Terraform can't see that this has to
  # wait for it, and would create both at the same time (Google: "API not enabled").
  # depends_on spells out the hidden dependency.
  depends_on = [google_project_service.apis]
}

# Write access on THIS repository only, not on the whole project.
resource "google_artifact_registry_repository_iam_member" "image_pusher" {
  project    = var.project_id
  location   = google_artifact_registry_repository.images.location
  repository = google_artifact_registry_repository.images.repository_id
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${google_service_account.image_pusher.email}"
}

# Only a job on the main branch may become the image pusher. A pull request (even from a
# teammate) builds and scans images but can't publish them.
# WHY attribute.ref AND NOT THE SUBJECT: the first version granted the exact subject
# "repo:<repo>:ref:refs/heads/main". The first real run was refused (403 getAccessToken),
# because GitHub's "sub" claim doesn't always have that shape: a repository can customise
# it, and some events format it differently. attribute.ref comes straight from the token's
# "ref" claim, which is always "refs/heads/main" for a job on main. Since this pool only
# admits jajji-platform tokens (attribute_condition), "ref = main" means exactly
# "a jajji-platform job on main". Pull requests have ref "refs/pull/N/merge" and stay out.
resource "google_service_account_iam_member" "image_pusher_wif" {
  service_account_id = google_service_account.image_pusher.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "${module.app_wif.ref_principal_prefix}refs/heads/main"
}
