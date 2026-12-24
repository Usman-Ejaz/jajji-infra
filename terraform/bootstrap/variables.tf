# Inputs of this stack. Values live in terraform.tfvars (same folder).
# Nothing here is a secret: IDs are not credentials. Secrets never go in Terraform.

variable "org_id" {
  description = "Numeric organization ID. Find it with: gcloud organizations list"
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.org_id))
    error_message = "org_id is the NUMBER from 'gcloud organizations list', not the domain name."
  }
}

variable "billing_account" {
  description = "Billing account ID, format XXXXXX-XXXXXX-XXXXXX."
  type        = string

  validation {
    condition     = can(regex("^[0-9A-F]{6}-[0-9A-F]{6}-[0-9A-F]{6}$", var.billing_account))
    error_message = "Format is XXXXXX-XXXXXX-XXXXXX (from 'gcloud billing accounts list')."
  }
}

variable "bootstrap_project_id" {
  description = "Project that holds Terraform state and CI identities."
  type        = string
}

variable "managed_project_ids" {
  description = <<-EOT
    Projects that CI's Terraform may manage. Add a project here only when a stack for it
    exists. Example: add "jajji-autos-staging" on the day you build staging.
  EOT
  type        = list(string)
}

variable "region" {
  description = "Default region. me-central1 = Doha, closest Google region to Pakistan."
  type        = string
}

variable "state_bucket_name" {
  description = "Bucket for Terraform state. Bucket names are global across all of Google Cloud."
  type        = string
}

variable "infra_repository" {
  description = "GitHub repo (OWNER/NAME) that holds this Terraform code. Only it may run Terraform in CI."
  type        = string
}

variable "enable_org_policies" {
  description = "Enforce the organization security rules in org-policies.tf."
  type        = bool
  default     = true
}

variable "manage_billing_iam" {
  description = <<-EOT
    Let CI read billing budgets (tf-plan) and manage them (tf-apply). Needs YOU to be a
    Billing Account Administrator when you apply. Set false if you are not.
  EOT
  type        = bool
  default     = true
}
