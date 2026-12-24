# ─── Identities ─────────────────────────────────────────────────────────────
# Least privilege: each identity gets exactly what its job needs, on the narrowest resource.
#
#   jajji-app-vm  (the VM itself)
#     • write logs and metrics
#     • read ONE secret (jajji-prod-env)
#     • pull images from ONE registry (in jajji-common)
#     • ADD files to the backup bucket (it cannot read, delete or overwrite them)
#
#   gha-deployer  (GitHub Actions deploy job of the app repo)
#     • open an IAP tunnel to THIS VM, log in with sudo, nothing else
#     • usable only by jobs of the app repo running on the main branch

resource "google_service_account" "vm" {
  project      = var.project_id
  account_id   = "jajji-app-vm"
  display_name = "Jajji app VM"
  description  = "Identity of jajji-app-1. Logs, metrics, its secret, image pulls, backup uploads."

  # Nothing above references the API resource, so Terraform can't see that this has to
  # wait for it, and would create both at the same time (Google: "API not enabled").
  # depends_on spells out the hidden dependency.
  depends_on = [google_project_service.apis]
}

resource "google_project_iam_member" "vm" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.vm.email}"
}

# Granted on the SECRET, not the project: a second secret added later is NOT readable by default.
resource "google_secret_manager_secret_iam_member" "vm_reads_env" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.app_env.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.vm.email}"
}

# The VM reads the origin certificate and key (Ansible installs them for Caddy).
# Granted per secret, not project-wide: a new secret added later is NOT readable by the
# VM until someone grants it here on purpose.
resource "google_secret_manager_secret_iam_member" "vm_reads_origin_tls" {
  for_each = google_secret_manager_secret.origin_tls

  project   = var.project_id
  secret_id = each.value.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.vm.email}"
}

# Cross-project grant: the registry is in jajji-common.
resource "google_artifact_registry_repository_iam_member" "vm_pulls_images" {
  project    = local.common.project_id
  location   = local.common.registry_location
  repository = local.common.registry_repository_id
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${google_service_account.vm.email}"
}

# objectCreator = upload only. A hacked VM can't wipe or download the backup history.
resource "google_storage_bucket_iam_member" "vm_writes_backups" {
  bucket = google_storage_bucket.backups.name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.vm.email}"
}

# ─── CI deployer ────────────────────────────────────────────────────────────

resource "google_service_account" "deployer" {
  project      = var.project_id
  account_id   = "gha-deployer"
  display_name = "GitHub Actions deployer"
  description  = "SSH via IAP to jajji-app-1 to run deploy.sh. Used by ${local.common.app_repository} (main branch only)."

  # Nothing above references the API resource, so Terraform can't see that this has to
  # wait for it, and would create both at the same time (Google: "API not enabled").
  # depends_on spells out the hidden dependency.
  depends_on = [google_project_service.apis]
}

# Only a job of the app repo running on main (a push/merge to main deploys). PR branches
# have a different ref and can't deploy. (Same reasoning as image_pusher_wif in common/main.tf:
# we match the token's "ref", not its "sub", whose format GitHub doesn't guarantee.) Anyone who can push to main can deploy, so keep
# write access to jajji-platform to the people you'd trust with production anyway.
resource "google_service_account_iam_member" "deployer_wif" {
  service_account_id = google_service_account.deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "${local.common.app_wif_ref_principal_prefix}refs/heads/main"
}

# Open an IAP tunnel to THIS instance only.
resource "google_iap_tunnel_instance_iam_member" "deployer" {
  project  = var.project_id
  zone     = var.zone
  instance = google_compute_instance.app.name
  role     = "roles/iap.tunnelResourceAccessor"
  member   = "serviceAccount:${google_service_account.deployer.email}"
}

# OS Login with sudo on THIS instance only. Deploying runs "docker compose", and being able
# to run Docker is root-equivalent anyway, so we grant admin login honestly rather than
# pretending a smaller role protects anything.
resource "google_compute_instance_iam_member" "deployer_login" {
  project       = var.project_id
  zone          = var.zone
  instance_name = google_compute_instance.app.name
  role          = "roles/compute.osAdminLogin"
  member        = "serviceAccount:${google_service_account.deployer.email}"
}

# "gcloud compute ssh" first looks up the instance (needs compute.instances.get).
resource "google_project_iam_member" "deployer_viewer" {
  project = var.project_id
  role    = "roles/compute.viewer"
  member  = "serviceAccount:${google_service_account.deployer.email}"
}

# OS Login rule: to log in to a VM that runs as a service account, you must be allowed to
# "act as" that service account. Granted on the VM's SA only.
resource "google_service_account_iam_member" "deployer_acts_as_vm" {
  service_account_id = google_service_account.vm.name
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.deployer.email}"
}
