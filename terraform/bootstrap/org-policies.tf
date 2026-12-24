# ─── Organization policies ──────────────────────────────────────────────────
# Org policies are guard rails for EVERY project in the organization. IAM decides WHO may
# do something; an org policy decides what may be done AT ALL, even by an owner.
#
# Google already turns several of these on for organizations created after 2024
# ("secure by default"). Writing them here makes them visible, reviewed and impossible to
# switch off quietly in the console without Terraform showing the drift.
#
# To apply these you need the "Organization Policy Administrator" role at the organization.
# Note: being Organization Administrator is NOT enough; that role doesn't include it.

locals {
  enforced_boolean_constraints = {
    # No service account keys anywhere. We use WIF, so nobody needs one.
    "iam.disableServiceAccountKeyCreation" = "No long-lived JSON keys; CI uses WIF."

    # Default service accounts don't get the "Editor" role automatically.
    "iam.automaticIamGrantsForDefaultServiceAccounts" = "Default SAs start with no roles."

    # SSH only through OS Login (Google identities + IAM), never through keys in metadata.
    "compute.requireOsLogin" = "SSH access is controlled by IAM and is audited."

    # VMs must use Shielded VM (secure boot, vTPM): rootkits are much harder.
    "compute.requireShieldedVm" = "Only verified boot images."

    # No serial console access (a backdoor that skips the firewall).
    "compute.disableSerialPortAccess" = "No serial console."

    # New projects don't get the "default" network with its wide-open firewall rules.
    "compute.skipDefaultNetworkCreation" = "Networks are created by Terraform only."

    # Buckets: IAM only, and never public.
    "storage.uniformBucketLevelAccess" = "No per-object ACLs."
    "storage.publicAccessPrevention"   = "No public buckets."
  }
}

resource "google_org_policy_policy" "enforced" {
  for_each = var.enable_org_policies ? local.enforced_boolean_constraints : {}

  name   = "organizations/${var.org_id}/policies/${each.key}"
  parent = "organizations/${var.org_id}"

  spec {
    rules {
      enforce = "TRUE"
    }
  }

  depends_on = [google_project_service.bootstrap]
}
