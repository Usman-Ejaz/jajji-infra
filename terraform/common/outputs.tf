# The production stack reads these through "terraform_remote_state".
# The app repo's GitHub variables also come from here (see docs/phase-2-terraform-guide.md).

output "project_id" {
  value = var.project_id
}

output "registry_location" {
  value = google_artifact_registry_repository.images.location
}

output "registry_repository_id" {
  value = google_artifact_registry_repository.images.repository_id
}

output "registry_url" {
  description = "Prefix for image names: <registry_url>/app:<sha>."
  value       = "${google_artifact_registry_repository.images.location}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"
}

output "app_wif_provider" {
  description = "GitHub variable GCP_WIF_PROVIDER (app repo)."
  value       = module.app_wif.provider_name
}

output "app_wif_principal_prefix" {
  description = "Used by production to let the app repo's deploy job become the deployer."
  value       = module.app_wif.principal_prefix
}

output "image_pusher_service_account" {
  description = "GitHub variable GCP_IMAGE_PUSHER_SA (app repo)."
  value       = google_service_account.image_pusher.email
}

output "app_repository" {
  value = var.app_repository
}
