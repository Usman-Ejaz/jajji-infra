variable "project_id" {
  description = "Project that holds the pool."
  type        = string
}

variable "pool_id" {
  description = "Short ID of the pool, e.g. github-infra. 4-32 chars, lowercase letters, digits, dashes."
  type        = string
}

variable "display_name" {
  description = "Name shown in the console (max 32 chars)."
  type        = string
}

variable "repositories" {
  description = "The ONLY GitHub repositories allowed to use this pool, as OWNER/NAME."
  type        = list(string)

  # A validation runs at plan time and stops mistakes before anything changes.
  validation {
    condition     = length(var.repositories) > 0 && alltrue([for r in var.repositories : can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", r))])
    error_message = "Give at least one repository, each as OWNER/NAME."
  }
}
