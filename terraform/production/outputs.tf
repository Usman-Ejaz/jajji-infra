output "vm_name" {
  value = google_compute_instance.app.name
}

output "vm_zone" {
  value = google_compute_instance.app.zone
}

output "vm_external_ip" {
  description = "Point Cloudflare A records here (proxied, orange cloud): @, www, api, admin."
  value       = google_compute_address.app.address
}

output "deployer_service_account" {
  description = "GitHub variable GCP_DEPLOYER_SA (app repo)."
  value       = google_service_account.deployer.email
}

output "vm_service_account" {
  value = google_service_account.vm.email
}

output "app_env_secret" {
  description = "Add the .env as a version of this secret (see secrets.tf)."
  value       = google_secret_manager_secret.app_env.secret_id
}

output "backup_bucket" {
  value = google_storage_bucket.backups.name
}

output "origin_tls_secrets" {
  description = "Add the Cloudflare origin certificate and key as versions of these secrets."
  value       = [for s in google_secret_manager_secret.origin_tls : s.secret_id]
}
