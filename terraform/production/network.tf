# ─── Network ────────────────────────────────────────────────────────────────
#
#   Internet ──► Cloudflare ──► [443] ──► VM          (everyone else: dropped)
#   You / CI ──► Google IAP ──► [22]  ──► VM          (IAP checks IAM first)
#
# Google Cloud firewalls DENY all incoming traffic unless a rule allows it ("implied deny").
# So the two rules below are the ENTIRE list of ways in. Outgoing traffic is allowed
# (the VM pulls images, sends email, installs updates).

# Our own VPC. "auto_create_subnetworks = false" = we choose every subnet (the "default"
# network creates one per region with wide-open rules; we don't use it).
resource "google_compute_network" "main" {
  project                 = var.project_id
  name                    = "jajji-vpc"
  auto_create_subnetworks = false

  depends_on = [google_project_service.apis]
}

resource "google_compute_subnetwork" "main" {
  project       = var.project_id
  name          = "jajji-${var.region}"
  region        = var.region
  network       = google_compute_network.main.id
  ip_cidr_range = var.subnet_cidr

  # Reach Google APIs (Artifact Registry, Secret Manager, GCS) over Google's network.
  private_ip_google_access = true

  # Flow logs: a record of connections in and out of the VM ("who talked to us, when").
  # Vital after an incident. Sampled at 50% and grouped per 10 minutes to keep the log
  # volume (and cost) tiny; well inside Cloud Logging's free 50 GiB/month.
  log_config {
    aggregation_interval = "INTERVAL_10_MIN"
    flow_sampling        = 0.5
    metadata             = "EXCLUDE_ALL_METADATA"
  }
}

# The VM's public address. "Static" = it survives VM restarts and rebuilds, so the
# Cloudflare DNS records never need changing. Costs ~$3-4/month while attached.
resource "google_compute_address" "app" {
  project      = var.project_id
  name         = "jajji-app-ip"
  region       = var.region
  address_type = "EXTERNAL"
  network_tier = "PREMIUM"

  depends_on = [google_project_service.apis]
}

# Rule 1: HTTPS only from Cloudflare. Someone who finds the VM's IP still can't reach it
# directly, so they can't bypass Cloudflare's WAF and DDoS protection.
resource "google_compute_firewall" "https_from_cloudflare" {
  project     = var.project_id
  name        = "allow-https-from-cloudflare"
  network     = google_compute_network.main.id
  description = "HTTPS to the web VM, only from Cloudflare's published IPv4 ranges."
  direction   = "INGRESS"
  priority    = 1000

  allow {
    protocol = "tcp"
    ports    = ["443"]
  }

  source_ranges = var.cloudflare_ipv4_ranges
  # Network TAGS pick which VMs a rule applies to. The VM carries "jajji-web".
  target_tags = ["jajji-web"]
}

# Rule 2: SSH only from Google's IAP range. Port 22 is NOT open to the internet. To SSH,
# a person or CI job asks IAP; IAP checks their IAM role, then forwards to the VM.
#   gcloud compute ssh jajji-app-1 --zone me-central1-a --tunnel-through-iap
resource "google_compute_firewall" "ssh_from_iap" {
  project     = var.project_id
  name        = "allow-ssh-from-iap"
  network     = google_compute_network.main.id
  description = "SSH only via Identity-Aware Proxy (35.235.240.0/20 is IAP's fixed range)."
  direction   = "INGRESS"
  priority    = 1000

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["jajji-ssh"]
}
