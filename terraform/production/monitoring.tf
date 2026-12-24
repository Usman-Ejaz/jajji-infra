# ─── Monitoring ─────────────────────────────────────────────────────────────
#
#   Uptime checks : Google probes each site every 5 minutes from 3 continents, THROUGH
#                   Cloudflare, exactly like a user. Off until go-live (enable_uptime_checks).
#   Disk alert    : the data or boot disk is over 85% full. Needs the Ops Agent (Ansible).
#
# Cloudflare tip: if "Bot Fight Mode" is on, it may block Google's probes. Then add a
# Cloudflare WAF "Skip" rule for the paths /up and /healthz.

resource "google_monitoring_notification_channel" "email" {
  project      = var.project_id
  display_name = "Jajji DevOps email"
  type         = "email"
  labels = {
    email_address = var.alert_email
  }

  depends_on = [google_project_service.apis]
}

locals {
  # One check per public hostname. /up is Laravel's health route; /healthz is the admin nginx's.
  uptime_targets = var.enable_uptime_checks ? {
    website = { host = var.domain, path = "/up" }
    api     = { host = "api.${var.domain}", path = "/up" }
    admin   = { host = "admin.${var.domain}", path = "/healthz" }
  } : {}
}

resource "google_monitoring_uptime_check_config" "site" {
  for_each = local.uptime_targets

  project      = var.project_id
  display_name = "${each.value.host}${each.value.path}"
  timeout      = "10s"
  period       = "300s"

  http_check {
    path         = each.value.path
    port         = 443
    use_ssl      = true
    validate_ssl = true
    accepted_response_status_codes {
      status_class = "STATUS_CLASS_2XX"
    }
  }

  monitored_resource {
    type = "uptime_url"
    labels = {
      project_id = var.project_id
      host       = each.value.host
    }
  }

  # Nothing above references the API resource, so Terraform can't see that this has to
  # wait for it, and would create both at the same time (Google: "API not enabled").
  # depends_on spells out the hidden dependency.
  depends_on = [google_project_service.apis]
}

# Fires when a site fails its check from ANY probe location for 10 minutes.
resource "google_monitoring_alert_policy" "site_down" {
  for_each = local.uptime_targets

  project      = var.project_id
  display_name = "DOWN: ${each.value.host}"
  combiner     = "OR"

  conditions {
    display_name = "Uptime check failing"
    condition_threshold {
      filter          = "metric.type=\"monitoring.googleapis.com/uptime_check/check_passed\" AND metric.label.check_id=\"${google_monitoring_uptime_check_config.site[each.key].uptime_check_id}\" AND resource.type=\"uptime_url\""
      comparison      = "COMPARISON_GT"
      threshold_value = 1
      duration        = "600s"

      aggregations {
        alignment_period     = "1200s"
        per_series_aligner   = "ALIGN_NEXT_OLDER"
        cross_series_reducer = "REDUCE_COUNT_FALSE"
        group_by_fields      = ["resource.label.*"]
      }

      trigger {
        count = 1
      }
    }
  }

  notification_channels = [google_monitoring_notification_channel.email.id]

  documentation {
    content   = "${each.value.host} is failing its health check. Runbook: jajji-infra/docs (section 'Site is down')."
    mime_type = "text/markdown"
  }
}

resource "google_monitoring_alert_policy" "disk_full" {
  project      = var.project_id
  display_name = "Disk over 85% on jajji-app-1"
  combiner     = "OR"

  conditions {
    display_name = "Disk usage > 85%"
    condition_threshold {
      filter          = "metric.type=\"agent.googleapis.com/disk/percent_used\" AND resource.type=\"gce_instance\" AND metric.label.state=\"used\""
      comparison      = "COMPARISON_GT"
      threshold_value = 85
      duration        = "600s"

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_MEAN"
      }

      trigger {
        count = 1
      }
    }
  }

  notification_channels = [google_monitoring_notification_channel.email.id]

  documentation {
    content   = "A disk is over 85% full. Usually: old Docker images (docker image prune -a) or a growing MySQL. Data disk can be grown live: raise data_disk_gb and apply, then resize2fs."
    mime_type = "text/markdown"
  }
}
