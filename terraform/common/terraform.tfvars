# Values for the common stack. No secrets here (see bootstrap/terraform.tfvars).

project_id      = "jajji-common"
region          = "me-central1"
billing_account = "01F285-1966F2-169278"
app_repository  = "Usman-Ejaz/jajji-platform"

budget_project_ids = [
  "jajji-bootstrap",
  "jajji-common",
  "jajji-autos",
]

# Stage 0 is estimated at ~$40-55/month in Doha. Alerts at 50%, 90%, 100% and when the
# forecast says we'll pass 100%. A budget only WARNS; it never stops anything.
monthly_budget  = 60
budget_currency = "USD" # CHECK: must match the billing account's currency

alert_email = "support.jajji.autos@gmail.com"
