# EU multi-region bucket (outside europe-west3) for the raw archive,
# kept for var.backup_retention_days. Filled by resilience.tf.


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

