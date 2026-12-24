# ─── Monthly budget alert ───────────────────────────────────────────────────
# IMPORTANT: a budget does NOT cap spending. It only emails you. Cloud bills keep running.
# That's why we alert early (50%) and on FORECAST (the bill is heading past 100%).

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

  # No "projects" list on purpose: the budget counts EVERYTHING billed to this account.
  # The account is Jajji-only, so this covers bootstrap, common, production, staging and
  # any project someone links later, with nothing to keep up to date.
  # (A project list would also force CI to read every project, including jajji-bootstrap,
  # where CI deliberately has no access.)
  budget_filter {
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
