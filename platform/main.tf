# SHP05 Vertex Auto Parts: the serverless live lane and the daily reliability table.
# Pub/Sub writes every event straight into BigQuery; SQL views do the cleaning.

data "google_project" "this" {}

locals {
  pubsub_agent = "serviceAccount:service-${data.google_project.this.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
  dataset      = "${var.project_id}.${var.dataset_id}"
  labels = {
    course  = "cloud-computing-srh"
    shipper = lower(var.shipper_id)
  }
}

resource "google_project_service" "services" {
  for_each = toset([
    "pubsub.googleapis.com",
    "bigquery.googleapis.com",
    "bigquerydatatransfer.googleapis.com",
    "monitoring.googleapis.com",
  ])
  service            = each.value
  disable_on_destroy = false
}

# ------------------------------------------------------------ ocean events

# Ocean carriers publish here. It replaces Kafka.
resource "google_pubsub_topic" "ocean_events" {
  name       = "ocean-events"
  labels     = local.labels
  depends_on = [google_project_service.services]
}

# Every ocean message, exactly as it arrived. `data` is STRING, not JSON,
# so a broken message is still stored instead of rejected.
resource "google_bigquery_table" "ocean_events_raw" {
  dataset_id          = var.dataset_id
  table_id            = "ocean_events_raw"
  deletion_protection = false
  description         = "Every ocean message as it arrived, written by a Pub/Sub BigQuery subscription"

  time_partitioning {
    type          = "DAY"
    field         = "publish_time"
    expiration_ms = 7776000000 # 90 days; the raw archive keeps its own copy
  }

  schema = jsonencode([
    { name = "subscription_name", type = "STRING" },
    { name = "message_id", type = "STRING" },
    { name = "publish_time", type = "TIMESTAMP" },
    { name = "attributes", type = "JSON" },
    { name = "data", type = "STRING" },
  ])

  labels = local.labels
}

# Pub/Sub's own service agent may write into the table.
resource "google_bigquery_table_iam_member" "pubsub_writes_ocean" {
  project    = var.project_id
  dataset_id = var.dataset_id
  table_id   = google_bigquery_table.ocean_events_raw.table_id
  role       = "roles/bigquery.dataEditor"
  member     = local.pubsub_agent
}

# Writes every message on the topic into the table. It replaces Dataflow.
resource "google_pubsub_subscription" "ocean_to_bigquery" {
  name  = "ocean-events-to-bigquery"
  topic = google_pubsub_topic.ocean_events.id

  bigquery_config {
    table          = "${local.dataset}.${google_bigquery_table.ocean_events_raw.table_id}"
    write_metadata = true
  }

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dead_letters.id
    max_delivery_attempts = 5
  }

  expiration_policy {
    ttl = ""
  }

  labels     = local.labels
  depends_on = [google_bigquery_table_iam_member.pubsub_writes_ocean]
}

# ------------------------------------------------------------------ views

# Does in SQL what Dataflow did: read the JSON, map the partner feed's renamed
# fields, drop broken events and unknown types, keep one row per event_id.
# Reads only the last day, so a query never scans the whole history.
resource "google_bigquery_table" "events_clean" {
  dataset_id          = var.dataset_id
  table_id            = "events_clean"
  deletion_protection = false
  description         = "Ocean and air events: parsed, checked, without duplicates"

  view {
    use_legacy_sql = false
    query          = <<-SQL
      WITH raw AS (
        SELECT publish_time, SAFE.PARSE_JSON(data) AS j
        FROM `${local.dataset}.ocean_events_raw`
        WHERE publish_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 DAY)
        UNION ALL
        SELECT publish_time, data AS j
        FROM `${local.dataset}.air_events_raw`
        WHERE publish_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 DAY)
      ),
      parsed AS (
        SELECT
          publish_time AS received_at,
          NULLIF(JSON_VALUE(j, '$.event_id'), '') AS event_id,
          NULLIF(JSON_VALUE(j, '$.shipment_id'), '') AS shipment_id,
          JSON_VALUE(j, '$.shipper_id') AS shipper_id,
          JSON_VALUE(j, '$.mode') AS mode,
          JSON_VALUE(j, '$.event_type') AS event_type,
          SAFE_CAST(COALESCE(JSON_VALUE(j, '$.event_time'), JSON_VALUE(j, '$.occurred_at')) AS TIMESTAMP) AS event_time,
          NULLIF(JSON_VALUE(j, '$.location'), '') AS location,
          COALESCE(JSON_VALUE(j, '$.carrier'), JSON_VALUE(j, '$.carrier_code')) AS carrier,
          JSON_VALUE(j, '$.origin') AS origin,
          JSON_VALUE(j, '$.destination') AS destination,
          JSON_VALUE(j, '$.trade_lane') AS trade_lane,
          SAFE_CAST(JSON_VALUE(j, '$.delay_hours') AS INT64) AS delay_hours
        FROM raw
      ),
      valid AS (
        SELECT *
        FROM parsed
        WHERE event_id IS NOT NULL
          AND shipment_id IS NOT NULL
          AND event_time IS NOT NULL
          AND location IS NOT NULL
          AND event_type IN ('BOOKED', 'GATE_IN', 'LOADED', 'DEPARTED', 'ARRIVED', 'DISCHARGED',
                             'GATE_OUT', 'RECEIVED', 'DELIVERED', 'DELAYED', 'CUSTOMS_HOLD')
      ),
      numbered AS (
        SELECT *, ROW_NUMBER() OVER (PARTITION BY event_id ORDER BY received_at) AS copy_number
        FROM valid
      )
      SELECT * EXCEPT (copy_number)
      FROM numbered
      WHERE copy_number = 1
    SQL
  }

  labels     = local.labels
  depends_on = [google_bigquery_table.ocean_events_raw]
}

# The ops view: the latest event for every shipment.
# Named ops_live_status because session 7 already has a view called live_status.
resource "google_bigquery_table" "ops_live_status" {
  dataset_id          = var.dataset_id
  table_id            = "ops_live_status"
  deletion_protection = false
  description         = "The latest event for every shipment"

  view {
    use_legacy_sql = false
    query          = <<-SQL
      SELECT * FROM `${local.dataset}.${google_bigquery_table.shipment_status.table_id}`
    SQL
  }

  labels = local.labels
}

# --------------------------------------------------- daily reliability table

# Every morning: on-time share per carrier on each of the launch customer's
# lanes, next to its target (65% ocean, 95% air). Uses every sailing or flight
# on the lane, not only the customer's own bookings, so each carrier has enough data.

resource "google_service_account" "bigquery_transfer" {
  project      = var.project_id
  account_id   = "bigquery-transfer"
  display_name = "BigQuery Scheduled Query Service Account"
}

resource "google_project_iam_member" "transfer_job_user" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.bigquery_transfer.email}"
}

resource "google_bigquery_dataset_iam_member" "transfer_data_editor" {
  project    = var.project_id
  dataset_id = var.dataset_id
  role       = "roles/bigquery.dataEditor"
  member     = "serviceAccount:${google_service_account.bigquery_transfer.email}"
}

resource "google_service_account_iam_member" "transfer_user" {
  service_account_id = google_service_account.bigquery_transfer.name
  role               = "roles/iam.serviceAccountUser"
  member             = "user:${var.operator_email}"
}

resource "google_bigquery_data_transfer_config" "lane_carrier_reliability" {
  display_name           = "${var.shipper_id} lane and carrier reliability"
  location               = var.region
  data_source_id         = "scheduled_query"
  schedule               = "every day 05:00"
  destination_dataset_id = var.dataset_id
  service_account_name   = google_service_account.bigquery_transfer.email

  params = {
    destination_table_name_template = "lane_carrier_reliability"
    write_disposition               = "WRITE_TRUNCATE"
    query                           = <<-SQL
      WITH lanes AS (
        SELECT DISTINCT mode, origin, destination, trade_lane
        FROM `${local.dataset}.bookings`
        WHERE shipper_id = '${var.shipper_id}'
      ),
      per_carrier AS (
        SELECT
          l.mode, l.origin, l.destination, l.trade_lane, s.carrier_code,
          COUNT(*) AS arrivals,
          ROUND(100 * COUNTIF(DATETIME_DIFF(s.actual_arrival, s.planned_arrival, HOUR) <= 24) / COUNT(*), 1) AS on_time_pct
        FROM lanes AS l
        JOIN `${local.dataset}.schedules` AS s
          ON s.mode = l.mode AND s.origin = l.origin AND s.destination = l.destination
        WHERE s.actual_arrival IS NOT NULL
        GROUP BY l.mode, l.origin, l.destination, l.trade_lane, s.carrier_code
      )
      SELECT
        *,
        IF(mode = 'AIR', 95, 65) AS target_pct,
        on_time_pct >= IF(mode = 'AIR', 95, 65) AS meets_target,
        CURRENT_DATE() AS calculated_on
      FROM per_carrier
      ORDER BY trade_lane, origin, destination, on_time_pct DESC
    SQL
  }

  depends_on = [
    google_project_service.services,
    google_project_iam_member.transfer_job_user,
    google_bigquery_dataset_iam_member.transfer_data_editor,
    google_service_account_iam_member.transfer_user
  ]
}

# ------------------------------------------------------------------- alert

resource "google_monitoring_notification_channel" "email" {
  display_name = "${var.shipper_id} platform: email"
  type         = "email"
  labels = {
    email_address = var.alert_email
  }
  user_labels = local.labels
  depends_on  = [google_project_service.services]
}

# If BigQuery stops accepting messages, they wait in the subscription and the
# oldest one gets older. That is the first sign the ops view is going stale.
resource "google_monitoring_alert_policy" "events_waiting" {
  display_name = "${var.shipper_id}: events are waiting too long"
  combiner     = "OR"

  conditions {
    display_name = "A message has waited more than ${var.alert_after_minutes} min"

    condition_threshold {
      filter          = "resource.type = \"pubsub_subscription\" AND resource.labels.subscription_id = one_of(\"ocean-events-to-bigquery\", \"air-events-to-bigquery\") AND metric.type = \"pubsub.googleapis.com/subscription/oldest_unacked_message_age\""
      comparison      = "COMPARISON_GT"
      threshold_value = var.alert_after_minutes * 60
      duration        = "60s"

      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_MAX"
      }

      trigger {
        count = 1
      }
    }
  }

  documentation {
    mime_type = "text/markdown"
    content   = <<-EOT
      Events are arriving but not reaching BigQuery, so the ops view is going stale.
      1. Open Pub/Sub > Subscriptions, pick the subscription named in this alert, and read its error.
      2. Most often the table's columns were changed, or the Pub/Sub service agent lost write access to the table.
    EOT
  }

  alert_strategy {
    auto_close = "1800s"
  }

  notification_channels = [google_monitoring_notification_channel.email.id]
  user_labels           = local.labels
}