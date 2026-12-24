# ─── The app's .env, in Secret Manager ──────────────────────────────────────
#
# Terraform creates the empty SECRET (the box). It NEVER creates a VERSION (the value).
#
# WHY: everything Terraform knows is written to its state file in plain text. A password
# given to Terraform would end up readable by anyone who can read the state bucket,
# including the read-only tf-plan identity. So a human adds the value directly:
#
#   gcloud secrets versions add jajji-prod-env --project jajji-autos --data-file=prod.env
#   shred -u prod.env        # then delete the local copy
#
# The VM reads it at deploy time (deploy.sh) with its own identity. Rotating a password =
# add a new version + redeploy. Old versions stay for rollback; disable them when done.

resource "google_secret_manager_secret" "app_env" {
  project   = var.project_id
  secret_id = "jajji-prod-env"

  # Keep the secret's data in Doha only, not spread across Google's regions.
  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }

  labels = {
    app = "jajji"
  }

  depends_on = [google_project_service.apis]
}
