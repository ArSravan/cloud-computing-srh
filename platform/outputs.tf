output "ocean_topic" {
  description = "Pass this to the generator as --pubsub-topic"
  value       = google_pubsub_topic.ocean_events.id
}

output "ops_view" {
  description = "Query this for the ops view"
  value       = "${local.dataset}.${google_bigquery_table.ops_live_status.table_id}"
}

output "webhook_url" {
  description = "Airlines post air events to this URL + /events"
  value       = google_cloud_run_v2_service.webhook.uri
}