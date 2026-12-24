resource "google_project_service" "apis" {
  for_each = toset([
    "compute.googleapis.com",       # VM, disks, network
    "iam.googleapis.com",           # service accounts
    "iap.googleapis.com",           # SSH tunnel through Identity-Aware Proxy
    "logging.googleapis.com",       # container logs (Ops Agent)
    "monitoring.googleapis.com",    # metrics, uptime checks, alerts
    "oslogin.googleapis.com",       # SSH users = Google identities
    "secretmanager.googleapis.com", # the app's .env
    "storage.googleapis.com",       # backup bucket
  ])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}
