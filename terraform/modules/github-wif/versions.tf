# A module only says which providers it needs; the caller configures them.
terraform {
  required_version = ">= 1.16, < 2.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.12, < 9.0"
    }
  }
}
