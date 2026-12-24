# Values for the bootstrap stack. Committed to git on purpose: there are no secrets here.
# RULE: if a value would let someone log in or read data, it does not belong in this file.

org_id               = "977234001720" # support-jajji-autos-org (gcloud organizations list)
billing_account      = "01F285-1966F2-169278"
bootstrap_project_id = "jajji-bootstrap"

# Only the projects that have a stack today. Staging is added when it gets built.
managed_project_ids = [
  "jajji-common",
  "jajji-autos",
]

region            = "me-central1"
state_bucket_name = "jajji-autos-tfstate"

# Only this repo's GitHub Actions may run Terraform. Renaming the repo? Update this first.
infra_repository = "Usman-Ejaz/jajji-infra"
