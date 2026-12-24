# ─── Monthly budget alert ───────────────────────────────────────────────────
# IMPORTANT: a budget does NOT cap spending. It only emails you. Cloud bills keep running.
# That's why we alert early (50%) and on FORECAST (the bill is heading past 100%).

# Budgets want project NUMBERS, not IDs. A "data" block READS something that exists;
# it never creates or changes it.
data "google_project" "budgeted" {
  for_each   = toset(var.budget_project_ids)
  project_id = each.value
}

resource "google_monitoring_notification_channel" "email" {
  project      = var.project_id
  display_name = "Jajji DevOps email"
  type         = "email"
  labels = {
    email_address = var.alert_email
  }

  depends_on = [google_project_service.apis]
}

resource "google_billing_budget" "monthly" {
  billing_account = var.billing_account
  display_name    = "Jajji monthly"

  budget_filter {
    projects        = [for p in data.google_project.budgeted : "projects/${p.number}"]
    calendar_period = "MONTH"
  }

  amount {
    specified_amount {
      currency_code = var.budget_currency
      units         = tostring(var.monthly_budget)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
  }
  threshold_rules {
    threshold_percent = 0.9
  }
  threshold_rules {
    threshold_percent = 1.0
  }
  threshold_rules {
    threshold_percent = 1.0
    spend_basis       = "FORECASTED_SPEND"
  }

  all_updates_rule {
    monitoring_notification_channels = [google_monitoring_notification_channel.email.id]
    # Also email the billing account's admins (Google's default behaviour).
    disable_default_iam_recipients = false
  }
}
