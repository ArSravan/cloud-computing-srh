# Safety parts: what the platform does when something breaks.
# 1. Raw archive: every message, as it arrived, also goes to the EU bucket
#    within 5 minutes (the replay source; written before anything parses it).
# 2. Dead letters: a message BigQuery refuses 5 times is parked, not retried forever.
# 3. Alerts: no events arriving, dead letters waiting, a lane with no good carrier.

locals {
  air_topic = "projects/${var.project_id}/topics/air-events"
}

# ------------------------------------------------------------ raw archive

# Pub/Sub's service agent may add files to the bucket (it never deletes).
resource "google_storage_bucket_iam_member" "pubsub_writes_archive" {
  for_each = toset(["roles/storage.objectCreator", "roles/storage.legacyBucketReader"])
  bucket   = google_storage_bucket.backup.name
  role     = each.value
  member   = local.pubsub_agent
}

resource "google_pubsub_subscription" "ocean_to_archive" {
  name  = "ocean-events-to-archive"
  topic = google_pubsub_topic.ocean_events.id

  cloud_storage_config {
    bucket          = google_storage_bucket.backup.name
    filename_prefix = "live/ocean/"
    filename_suffix = ".json"
    max_duration    = "300s"
  }

  expiration_policy {
    ttl = ""
  }

  labels     = local.labels
  depends_on = [google_storage_bucket_iam_member.pubsub_writes_archive]
}

resource "google_pubsub_subscription" "air_to_archive" {
  name  = "air-events-to-archive"
  topic = local.air_topic

  cloud_storage_config {
    bucket          = google_storage_bucket.backup.name
    filename_prefix = "live/air/"
    filename_suffix = ".json"
    max_duration    = "300s"
  }

  expiration_policy {
    ttl = ""
  }

  labels     = local.labels
  depends_on = [google_storage_bucket_iam_member.pubsub_writes_archive]
}

# ----------------------------------------------------------- dead letters

resource "google_pubsub_topic" "dead_letters" {
  name   = "events-dead-letter"
  labels = local.labels
}

# A topic without a subscription drops messages, so this one keeps them 7 days.
resource "google_pubsub_subscription" "dead_letters_hold" {
  name                       = "events-dead-letter-hold"
  topic                      = google_pubsub_topic.dead_letters.id
  message_retention_duration = "604800s"

  expiration_policy {
    ttl = ""
  }

  labels = local.labels
}

# Pub/Sub's service agent may move a message to the dead-letter topic ...
resource "google_pubsub_topic_iam_member" "pubsub_publishes_dead_letters" {
  topic  = google_pubsub_topic.dead_letters.name
  role   = "roles/pubsub.publisher"
  member = local.pubsub_agent
}

# ... and take it off the subscription it came from.
resource "google_pubsub_subscription_iam_member" "pubsub_forwards_dead_letters" {
  for_each     = toset(["ocean-events-to-bigquery", "air-events-to-bigquery"])
  subscription = each.value
  role         = "roles/pubsub.subscriber"
  member       = local.pubsub_agent
  depends_on   = [google_pubsub_subscription.ocean_to_bigquery]
}

# ----------------------------------------------------------------- alerts

# Today's alert only fires when events arrive but get stuck. If the webhook or
# a producer stops, nothing arrives and nothing waits, so it stays silent.
resource "google_monitoring_alert_policy" "no_events" {
  display_name = "${var.shipper_id}: no events arriving"
  combiner     = "OR"
  enabled      = var.traffic_alert_enabled

  conditions {
    display_name = "No message published for 15 min"

    condition_absent {
      filter   = "resource.type = \"pubsub_topic\" AND resource.labels.topic_id = one_of(\"ocean-events\", \"air-events\") AND metric.type = \"pubsub.googleapis.com/topic/send_request_count\""
      duration = "900s"

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_SUM"
      }
    }
  }

  documentation {
    mime_type = "text/markdown"
    content   = <<-EOT
      No ocean or air events for 15 minutes, so the ops view is going stale.
      1. Air: open Cloud Run > air-webhook > Logs and look for errors or 401s.
      2. Ocean: check that the ocean producer is running.
    EOT
  }

  alert_strategy {
    auto_close = "1800s"
  }

  notification_channels = [google_monitoring_notification_channel.email.id]
  user_labels           = local.labels
}

resource "google_monitoring_alert_policy" "dead_letters" {
  display_name = "${var.shipper_id}: messages in the dead-letter topic"
  combiner     = "OR"

  conditions {
    display_name = "At least one dead letter is waiting"

    condition_threshold {
      filter          = "resource.type = \"pubsub_subscription\" AND resource.labels.subscription_id = \"events-dead-letter-hold\" AND metric.type = \"pubsub.googleapis.com/subscription/num_undelivered_messages\""
      comparison      = "COMPARISON_GT"
      threshold_value = 0
      duration        = "60s"

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_MAX"
      }
    }
  }

  documentation {
    mime_type = "text/markdown"
    content   = <<-EOT
      BigQuery refused a message 5 times. Pull it to see why:
      gcloud pubsub subscriptions pull events-dead-letter-hold --limit 5
    EOT
  }

  alert_strategy {
    auto_close = "1800s"
  }

  notification_channels = [google_monitoring_notification_channel.email.id]
  user_labels           = local.labels
}

# Every morning after the reliability table is rebuilt: fail, on purpose,
# if any lane has no carrier that meets its target.
resource "google_bigquery_data_transfer_config" "reliability_check" {
  display_name         = "${var.shipper_id} reliability check"
  location             = var.region
  data_source_id       = "scheduled_query"
  schedule             = "every day 05:30"
  service_account_name = google_service_account.bigquery_transfer.email

  params = {
    query = <<-SQL
      DECLARE lanes_failing INT64 DEFAULT (
        SELECT COUNT(*) FROM (
          SELECT mode, origin, destination
          FROM `${local.dataset}.lane_carrier_reliability`
          GROUP BY mode, origin, destination
          HAVING NOT LOGICAL_OR(meets_target)
        )
      );
      IF lanes_failing > 0 THEN
        RAISE USING MESSAGE = FORMAT('RELIABILITY ALERT: %d ${var.shipper_id} lanes have no carrier meeting the target', lanes_failing);
      END IF;
    SQL
  }

  depends_on = [google_bigquery_data_transfer_config.lane_carrier_reliability]
}

# Turns the failed check into an email.
resource "google_monitoring_alert_policy" "reliability" {
  display_name = "${var.shipper_id}: a lane has no carrier meeting the target"
  combiner     = "OR"

  conditions {
    display_name = "Reliability check failed"

    condition_matched_log {
      filter = "severity >= ERROR AND \"RELIABILITY ALERT\""
    }
  }

  documentation {
    mime_type = "text/markdown"
    content   = "Open table lane_carrier_reliability and look for lanes where every carrier has meets_target = false."
  }

  alert_strategy {
    notification_rate_limit {
      period = "3600s"
    }
    auto_close = "86400s"
  }

  notification_channels = [google_monitoring_notification_channel.email.id]
  user_labels           = local.labels
}