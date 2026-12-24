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
#   principal://…/subject/SUBJECT              → one repo + one branch, e.g. "repo:O/R:ref:refs/heads/main"
#   principalSet://…/attribute.ref/REF        → every job on that branch, e.g. "refs/heads/main".
#                                               Safe because the pool only admits our repos.
#   principalSet://…/attribute.repository/REPO → every job in that repo (any branch, any PR)
#   principalSet://…/attribute.event_ref/EVENT:REF → jobs started a certain way on a certain branch
output "principal_prefix" {
  description = "Append a GitHub subject to get one exact principal."
  value       = "principal://iam.googleapis.com/${google_iam_workload_identity_pool.this.name}/subject/"
}

output "ref_principal_prefix" {
  description = "Append a git ref, e.g. refs/heads/main: every job on that branch of the pool's repositories."
  value       = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.this.name}/attribute.ref/"
}

output "event_ref_principal_prefix" {
  description = "Append EVENT:REF, e.g. workflow_dispatch:refs/heads/main. Combine with the pool's repository condition."
  value       = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.this.name}/attribute.event_ref/"
}

output "repository_principal_prefix" {
  description = "Append OWNER/NAME to get every job of that repository."
  value       = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.this.name}/attribute.repository/"
}
