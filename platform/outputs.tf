output "ocean_topic" {
  description = "Pass this to the generator as --pubsub-topic"
  value       = google_pubsub_topic.ocean_events.id
}

output "ops_view" {
  description = "Query this for the ops view"
  value       = "${local.dataset}.${google_bigquery_table.ops_live_status.table_id}"
}