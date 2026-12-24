# After apply, print these with:  terraform output
# They go into the infra repo's GitHub settings (Settings → Secrets and variables → Actions → Variables).
# They are identifiers, not secrets, so they're "variables", not "secrets".

output "state_bucket" {
  description = "Bucket that stores all Terraform state."
  value       = google_storage_bucket.tfstate.name
}

output "gcp_wif_provider" {
  description = "GitHub variable GCP_WIF_PROVIDER (infra repo)."
  value       = module.infra_wif.provider_name
}

output "tf_plan_service_account" {
  description = "GitHub variable GCP_TF_PLAN_SA (infra repo)."
  value       = google_service_account.tf_plan.email
}

output "tf_apply_service_account" {
  description = "GitHub variable GCP_TF_APPLY_SA (infra repo)."
  value       = google_service_account.tf_apply.email
}
