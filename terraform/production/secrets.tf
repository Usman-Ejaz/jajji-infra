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

# ─── Cloudflare origin certificate (what the VM shows Cloudflare) ────────────
#
# Cloudflare → SSL/TLS → Origin Server → Create Certificate gives you two pieces of text:
#   the certificate (public)  → jajji-origin-cert
#   the private key (SECRET)  → jajji-origin-key
# Same rule as above: Terraform makes the boxes, a human adds the values, and Ansible
# copies them onto the VM (/opt/jajji/certs, root-only) using the VM's own identity.
#
# Why Secret Manager and not a file in the Ansible repo: the key never sits in git, on a
# laptop or in CI logs, every read is audit-logged, and replacing the cert is one command.

resource "google_secret_manager_secret" "origin_tls" {
  for_each = toset(["jajji-origin-cert", "jajji-origin-key"])

  project   = var.project_id
  secret_id = each.value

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
