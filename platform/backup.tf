# Nightly backup: yesterday's raw events, copied to a bucket in the EU
# multi-region (outside europe-west3), kept for var.backup_retention_days.

resource "google_storage_bucket" "backup" {
  name                        = "${var.project_id}-backup-eu"
  location                    = "EU"
  uniform_bucket_level_access = true
  labels                      = local.labels

  lifecycle_rule {
    condition {
      age = var.backup_retention_days
    }
    action {
      type = "Delete"
    }
  }
}

# The scheduled queries' service account may write the backup files.
resource "google_storage_bucket_iam_member" "transfer_writes_backup" {
  bucket = google_storage_bucket.backup.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.bigquery_transfer.email}"
}

resource "google_bigquery_data_transfer_config" "nightly_backup" {
  display_name         = "Nightly raw events backup"
  location             = var.region
  data_source_id       = "scheduled_query"
  schedule             = "every day 02:00"
  service_account_name = google_service_account.bigquery_transfer.email

  params = {
    query = <<-SQL
      DECLARE day STRING DEFAULT CAST(DATE_SUB(@run_date, INTERVAL 1 DAY) AS STRING);

      EXECUTE IMMEDIATE FORMAT("""
        EXPORT DATA OPTIONS (uri = 'gs://${google_storage_bucket.backup.name}/ocean/%s/*.json.gz',
                             format = 'JSON', compression = 'GZIP', overwrite = true) AS
        SELECT * FROM `${local.dataset}.ocean_events_raw` WHERE DATE(publish_time) = '%s'
      """, day, day);

      EXECUTE IMMEDIATE FORMAT("""
        EXPORT DATA OPTIONS (uri = 'gs://${google_storage_bucket.backup.name}/air/%s/*.json.gz',
                             format = 'JSON', compression = 'GZIP', overwrite = true) AS
        SELECT * FROM `${local.dataset}.air_events_raw` WHERE DATE(publish_time) = '%s'
      """, day, day);
    SQL
  }

  depends_on = [
    google_storage_bucket_iam_member.transfer_writes_backup,
    google_project_iam_member.transfer_job_user,
    google_bigquery_dataset_iam_member.transfer_data_editor,
    google_service_account_iam_member.transfer_user,
  ]
}