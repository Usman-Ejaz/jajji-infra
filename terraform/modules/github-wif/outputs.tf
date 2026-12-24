# Outputs are a module's "return values". Callers use them to build IAM principals.

output "pool_name" {
  description = "Full pool name: projects/NUMBER/locations/global/workloadIdentityPools/ID."
  value       = google_iam_workload_identity_pool.this.name
}

output "provider_name" {
  description = "Full provider name. Put this in the GitHub workflow as workload_identity_provider."
  value       = google_iam_workload_identity_pool_provider.github.name
}

# Helpers so callers don't hand-build these long strings (and get them wrong).
#
#   principal://…/subject/SUBJECT       → exactly ONE GitHub identity, e.g. one repo + one environment
#   principalSet://…/attribute.repository/REPO → every job in that repo (any branch, any PR)
output "principal_prefix" {
  description = "Append a GitHub subject to get one exact principal."
  value       = "principal://iam.googleapis.com/${google_iam_workload_identity_pool.this.name}/subject/"
}

output "repository_principal_prefix" {
  description = "Append OWNER/NAME to get every job of that repository."
  value       = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.this.name}/attribute.repository/"
}
