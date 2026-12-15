# The air webhook on Cloud Run. It replaces App Engine (ADR 006): Cloud Run
# bills only while a request is being handled, App Engine 15 minutes after each.

resource "google_project_service" "webhook_apis" {
  for_each = toset([
    "run.googleapis.com",
    "artifactregistry.googleapis.com",
    "secretmanager.googleapis.com",
  ])
  service            = each.value
  disable_on_destroy = false
}

# Where the webhook's container image is stored.
resource "google_artifact_registry_repository" "services" {
  location      = var.region
  repository_id = "services"
  format        = "DOCKER"
  labels        = local.labels
  depends_on    = [google_project_service.webhook_apis]
}

# The key airlines must send. Only the empty secret is created here; its value
# is added with gcloud, so it never appears in Terraform state or in Git.
resource "google_secret_manager_secret" "webhook_key" {
  secret_id = "webhook-key"
  labels    = local.labels

  replication {
    user_managed {
      replicas {
        location = var.region
      }
    }
  }

  depends_on = [google_project_service.webhook_apis]
}

# The webhook's own identity: it may publish to air-events and read its key, nothing else.
resource "google_service_account" "webhook" {
  account_id   = "air-webhook"
  display_name = "Air webhook on Cloud Run"
}

resource "google_pubsub_topic_iam_member" "webhook_publishes" {
  topic  = "air-events"
  role   = "roles/pubsub.publisher"
  member = "serviceAccount:${google_service_account.webhook.email}"
}

resource "google_secret_manager_secret_iam_member" "webhook_reads_key" {
  secret_id = google_secret_manager_secret.webhook_key.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.webhook.email}"
}

resource "google_cloud_run_v2_service" "webhook" {
  name                = "air-webhook"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  deletion_protection = false
  labels              = local.labels

  template {
    service_account = google_service_account.webhook.email

    scaling {
      min_instance_count = 0 # nothing runs, and nothing bills, without traffic
      max_instance_count = 2 # a ceiling on cost
    }

    containers {
      image = var.webhook_image

      resources {
        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
        cpu_idle = true # request-based billing: CPU is billed only during requests
      }

      env {
        name  = "GOOGLE_CLOUD_PROJECT"
        value = var.project_id
      }

      env {
        name  = "PUBSUB_TOPIC"
        value = "air-events"
      }

      env {
        name = "WEBHOOK_KEY"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.webhook_key.secret_id
            version = "latest"
          }
        }
      }
    }
  }

  depends_on = [
    google_secret_manager_secret_iam_member.webhook_reads_key,
    google_pubsub_topic_iam_member.webhook_publishes,
  ]

  lifecycle {
    ignore_changes = [
      labels,
      client,
      client_version,
      template[0].labels
    ]
  }
}

# Airlines are outside Google, so anyone may call the URL; the app checks the key.
resource "google_cloud_run_v2_service_iam_member" "anyone_can_call" {
  name     = google_cloud_run_v2_service.webhook.name
  location = var.region
  role     = "roles/run.invoker"
  member   = "allUsers"
}