variable "project_id" {
  description = "The shared project."
  type        = string
}

variable "region" {
  description = "Region for the image registry. Same as the VM: pulls stay inside the region (fast, no transfer cost)."
  type        = string
}

variable "billing_account" {
  description = "Billing account the budget watches."
  type        = string
}

variable "app_repository" {
  description = "GitHub repo (OWNER/NAME) of the application. Only it may push images."
  type        = string
}

variable "budget_project_ids" {
  description = "Projects whose spending counts toward the monthly budget."
  type        = list(string)
}

variable "monthly_budget" {
  description = "Monthly budget amount, in the billing account's currency."
  type        = number
}

variable "budget_currency" {
  description = <<-EOT
    MUST equal the billing account's currency, or the API rejects the budget.
    Check in Console → Billing → Account management (e.g. USD or PKR).
  EOT
  type        = string
}

variable "alert_email" {
  description = "Who gets budget and uptime alerts."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.alert_email))
    error_message = "Set alert_email in terraform.tfvars to a real email address."
  }
}

variable "images_to_keep" {
  description = "Newest image versions kept per image, whatever their age. Rollback reaches this far back."
  type        = number
  default     = 15
}
