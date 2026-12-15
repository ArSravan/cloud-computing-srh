# Live status at 64 events a second: the ops view reads one small table that is
# refreshed every minute, instead of re-reading raw events on every look.
#
#   ocean-events / air-events --(BigQuery subscriptions)--> *_events_recent
#   (hourly partitions, kept 1 day) --(refresh_status, every minute)-->
#   shipment_status (one row per shipment) --> view ops_live_status

locals {
  recent_schema = jsonencode([
    { name = "subscription_name", type = "STRING" },
    { name = "message_id", type = "STRING" },
    { name = "publish_time", type = "TIMESTAMP" },
    { name = "attributes", type = "JSON" },
    { name = "data", type = "STRING" },
  ])
  recent_topics = {
    ocean = google_pubsub_topic.ocean_events.id
    air   = local.air_topic
  }
}

resource "google_project_service" "scheduler" {
  service            = "cloudscheduler.googleapis.com"
  disable_on_destroy = false
}

# ------------------------------------------------- recent events (1 day)

# Hourly partitions: the minute refresh reads only the newest hour, about
# 100 MB at 64 events a second, not the whole day.
resource "google_bigquery_table" "recent" {
  for_each            = local.recent_topics
  dataset_id          = var.dataset_id
  table_id            = "${each.key}_events_recent"
  deletion_protection = false
  description         = "${each.key} messages from the last day, for the minute refresh"

  time_partitioning {
    type          = "HOUR"
    field         = "publish_time"
    expiration_ms = 86400000
  }

  schema = local.recent_schema
  labels = local.labels
}

resource "google_bigquery_table_iam_member" "pubsub_writes_recent" {
  for_each   = local.recent_topics
  project    = var.project_id
  dataset_id = var.dataset_id
  table_id   = google_bigquery_table.recent[each.key].table_id
  role       = "roles/bigquery.dataEditor"
  member     = local.pubsub_agent
}

resource "google_pubsub_subscription" "to_recent" {
  for_each = local.recent_topics
  name     = "${each.key}-events-to-recent"
  topic    = each.value

  bigquery_config {
    table          = "${local.dataset}.${google_bigquery_table.recent[each.key].table_id}"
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
  depends_on = [google_bigquery_table_iam_member.pubsub_writes_recent]
}

resource "google_pubsub_subscription_iam_member" "recent_forwards_dead_letters" {
  for_each     = local.recent_topics
  subscription = google_pubsub_subscription.to_recent[each.key].name
  role         = "roles/pubsub.subscriber"
  member       = local.pubsub_agent
}

# -------------------------------------------------- one row per shipment

resource "google_bigquery_table" "shipment_status" {
  dataset_id          = var.dataset_id
  table_id            = "shipment_status"
  deletion_protection = false
  description         = "Latest event for every shipment, refreshed every minute"

  clustering = ["shipper_id"]

  schema = jsonencode([
    { name = "shipment_id", type = "STRING" },
    { name = "shipper_id", type = "STRING" },
    { name = "mode", type = "STRING" },
    { name = "event_type", type = "STRING" },
    { name = "event_time", type = "TIMESTAMP" },
    { name = "location", type = "STRING" },
    { name = "carrier", type = "STRING" },
    { name = "origin", type = "STRING" },
    { name = "destination", type = "STRING" },
    { name = "trade_lane", type = "STRING" },
    { name = "delay_hours", type = "INT64" },
    { name = "received_at", type = "TIMESTAMP" },
  ])

  labels = local.labels
}

# Reads the last 5 minutes of recent events (same cleaning rules as
# events_clean), keeps the newest event per shipment, and merges it in.
# Delivered shipments leave the table after 7 days, so it stays small.
resource "google_bigquery_routine" "refresh_status" {
  dataset_id   = var.dataset_id
  routine_id   = "refresh_status"
  routine_type = "PROCEDURE"
  language     = "SQL"

  definition_body = <<-SQL
    MERGE `${local.dataset}.shipment_status` AS s
    USING (
      WITH raw AS (
        SELECT publish_time, SAFE.PARSE_JSON(data) AS j
        FROM `${local.dataset}.ocean_events_recent`
        WHERE publish_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 5 MINUTE)
        UNION ALL
        SELECT publish_time, SAFE.PARSE_JSON(data) AS j
        FROM `${local.dataset}.air_events_recent`
        WHERE publish_time > TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 5 MINUTE)
      ),
      parsed AS (
        SELECT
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
          SAFE_CAST(JSON_VALUE(j, '$.delay_hours') AS INT64) AS delay_hours,
          publish_time AS received_at,
          NULLIF(JSON_VALUE(j, '$.event_id'), '') AS event_id
        FROM raw
      ),
      valid AS (
        SELECT * EXCEPT (event_id)
        FROM parsed
        WHERE event_id IS NOT NULL
          AND shipment_id IS NOT NULL
          AND event_time IS NOT NULL
          AND location IS NOT NULL
          AND event_type IN ('BOOKED', 'GATE_IN', 'LOADED', 'DEPARTED', 'ARRIVED', 'DISCHARGED',
                             'GATE_OUT', 'RECEIVED', 'DELIVERED', 'DELAYED', 'CUSTOMS_HOLD')
      )
      SELECT * FROM valid
      QUALIFY ROW_NUMBER() OVER (PARTITION BY shipment_id ORDER BY event_time DESC, received_at DESC) = 1
    ) AS n
    ON s.shipment_id = n.shipment_id
    WHEN MATCHED AND n.event_time > s.event_time THEN UPDATE SET
      shipper_id = n.shipper_id, mode = n.mode, event_type = n.event_type,
      event_time = n.event_time, location = n.location, carrier = n.carrier,
      origin = n.origin, destination = n.destination, trade_lane = n.trade_lane,
      delay_hours = n.delay_hours, received_at = n.received_at
    WHEN NOT MATCHED THEN INSERT ROW;

    DELETE FROM `${local.dataset}.shipment_status`
    WHERE event_type = 'DELIVERED'
      AND event_time < TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 7 DAY);
  SQL

  depends_on = [google_bigquery_table.recent, google_bigquery_table.shipment_status]
}

# --------------------------------------------- run the refresh every minute

# BigQuery scheduled queries can run at most every 5 minutes, which would break
# the 2-minute freshness target. Cloud Scheduler calls BigQuery every minute.
resource "google_cloud_scheduler_job" "refresh_status" {
  name             = "refresh-shipment-status"
  region           = var.region
  description      = "Runs freight.refresh_status() every minute"
  schedule         = "* * * * *"
  time_zone        = "Etc/UTC"
  attempt_deadline = "60s"

  http_target {
    http_method = "POST"
    uri         = "https://bigquery.googleapis.com/bigquery/v2/projects/${var.project_id}/jobs"
    headers     = { "Content-Type" = "application/json" }
    body = base64encode(jsonencode({
      jobReference = { location = var.region }
      configuration = {
        query = {
          query        = "CALL `${local.dataset}.refresh_status`()"
          useLegacySql = false
        }
      }
    }))

    oauth_token {
      service_account_email = google_service_account.bigquery_transfer.email
      scope                 = "https://www.googleapis.com/auth/cloud-platform"
    }
  }

  depends_on = [google_project_service.scheduler, google_bigquery_routine.refresh_status]
}