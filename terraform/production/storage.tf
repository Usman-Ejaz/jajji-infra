# ─── Backup bucket ──────────────────────────────────────────────────────────
# Nightly MySQL dumps (written by the backup job Ansible installs). Two backups of different
# kinds: disk snapshots (vm.tf, whole disk, fast restore) + dumps here (portable SQL,
# can be restored into any MySQL, e.g. Cloud SQL at Stage 1).

# ACCEPTED SCANNER FINDING (Trivy GCP-0078, "versioning not enabled"):
# Google doesn't allow versioning AND a retention policy on the same bucket. The retention
# policy is the stronger protection here (nothing can be deleted or overwritten for 7 days),
# so we keep it and tell the scanner this is deliberate.
#trivy:ignore:GCP-0078
resource "google_storage_bucket" "backups" {
  project  = var.project_id
  name     = "${var.project_id}-backups"
  location = upper(var.region)

  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  # Retention policy: no object can be deleted or overwritten for 7 days, by ANYONE,
  # including an attacker who steals the VM's identity (ransomware's first move is deleting
  # backups). Not "locked", so you can still change the period later.
  retention_policy {
    retention_period = 7 * 24 * 60 * 60
    is_locked        = false
  }

  lifecycle_rule {
    condition {
      age = var.backup_retention_days
    }
    action {
      type = "Delete"
    }
  }

  # Keep the bucket even if someone removes it from the code.
  lifecycle {
    prevent_destroy = true
  }

  depends_on = [google_project_service.apis]
}
