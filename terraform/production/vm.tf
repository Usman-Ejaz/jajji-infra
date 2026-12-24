# ─── The VM ─────────────────────────────────────────────────────────────────
#
# Two disks, on purpose:
#   boot disk  (20 GB) : OS + Docker. Disposable: we can rebuild the VM from Ansible.
#   data disk  (30 GB) : /mnt/data = MySQL + uploads. The only thing that MUST survive.
#
# Keeping data on its own disk means: resize the VM, change the OS, even delete and
# recreate the VM, and the data disk just gets attached to the new one.

resource "google_compute_disk" "data" {
  project = var.project_id
  name    = "jajji-data"
  zone    = var.zone
  type    = "pd-balanced" # SSD-backed, the cheapest type that's fine for MySQL at this size
  size    = var.data_disk_gb

  # Terraform will refuse any plan that deletes this disk.
  lifecycle {
    prevent_destroy = true
  }

  depends_on = [google_project_service.apis]
}

# Daily snapshot of the data disk: a whole-disk copy you can restore in minutes.
# Snapshots are incremental (only changed blocks are stored), so they're cheap.
resource "google_compute_resource_policy" "daily_snapshot" {
  project = var.project_id
  name    = "jajji-data-daily"
  region  = var.region

  snapshot_schedule_policy {
    schedule {
      daily_schedule {
        days_in_cycle = 1
        start_time    = "22:00" # UTC = 03:00 in Pakistan, the quietest hour
      }
    }
    retention_policy {
      max_retention_days    = var.snapshot_retention_days
      on_source_disk_delete = "KEEP_AUTO_SNAPSHOTS" # if the disk is deleted, keep its snapshots
    }
    snapshot_properties {
      storage_locations = [var.region]
      labels = {
        app = "jajji"
      }
    }
  }

  # Nothing above references the API resource, so Terraform can't see that this has to
  # wait for it, and would create both at the same time (Google: "API not enabled").
  # depends_on spells out the hidden dependency.
  depends_on = [google_project_service.apis]
}

resource "google_compute_disk_resource_policy_attachment" "data_daily" {
  project = var.project_id
  name    = google_compute_resource_policy.daily_snapshot.name
  disk    = google_compute_disk.data.name
  zone    = var.zone
}

# ACCEPTED SCANNER FINDING (Trivy GCP-0031, "instance has a public IP"):
# Cloudflare must reach the VM, so it needs a public address. It's guarded by the firewall:
# only Cloudflare (443) and IAP (22) can connect. A later upgrade that removes the public IP
# completely is a Cloudflare Tunnel + Cloud NAT.
#trivy:ignore:GCP-0031
resource "google_compute_instance" "app" {
  project      = var.project_id
  name         = "jajji-app-1"
  zone         = var.zone
  machine_type = var.machine_type

  # These tags are what the firewall rules in network.tf look for.
  tags = ["jajji-web", "jajji-ssh"]

  boot_disk {
    auto_delete = true
    initialize_params {
      image = var.boot_image
      size  = var.boot_disk_gb
      type  = "pd-balanced"
    }
  }

  attached_disk {
    source      = google_compute_disk.data.id
    device_name = "data" # appears in the VM as /dev/disk/by-id/google-data (Ansible mounts it)
    mode        = "READ_WRITE"
  }

  network_interface {
    subnetwork = google_compute_subnetwork.main.id
    access_config {
      nat_ip       = google_compute_address.app.address
      network_tier = "PREMIUM"
    }
  }

  # The identity programs on the VM use to call Google APIs. Its permissions come ONLY from
  # its IAM roles (iam.tf); the "cloud-platform" scope just stops scopes from limiting it further.
  service_account {
    email  = google_service_account.vm.email
    scopes = ["cloud-platform"]
  }

  # Shielded VM: the firmware checks the bootloader and kernel are signed (secure boot),
  # and a virtual TPM records what booted, so tampering shows up in integrity monitoring.
  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  metadata = {
    enable-oslogin         = "TRUE"  # SSH users = Google identities with IAM roles
    block-project-ssh-keys = "TRUE"  # ignore any SSH keys pasted into project metadata
    serial-port-enable     = "FALSE" # no serial console
  }

  scheduling {
    automatic_restart   = true      # restart the VM if Google's host crashes
    on_host_maintenance = "MIGRATE" # live-migrate during Google maintenance (no downtime)
  }

  # Changing machine_type needs a stop/start. Allow Terraform to do that (≈1 min downtime).
  allow_stopping_for_update = true
  # The API refuses to delete the VM while this is true. Delete = remove this line first.
  deletion_protection = true

  lifecycle {
    # "debian-12" always means the NEWEST Debian 12 image. Without this, every new image
    # Google publishes would make Terraform want to REBUILD the VM. OS updates come from
    # unattended-upgrades (Ansible) instead.
    ignore_changes = [boot_disk[0].initialize_params[0].image]
  }

  depends_on = [
    google_project_service.apis,
    google_project_iam_member.vm,
  ]
}
