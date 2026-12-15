
# SHP05 Vertex Auto Parts: freight platform

My individual project for Cloud Computing and Data Architectures (SRH Hamburg,
winter 2026). My launch customer is SHP05 Vertex Auto Parts:
data no more than 2 minutes old, 65% / 95% on time per ocean / air lane, $150 a month.

- Architecture: [docs/architecture/v1.md](docs/architecture/v1.md)
- Decisions: [ADR 001](docs/adr/001-processing-pattern.md), [ADR 002](docs/adr/002-serverless-ingest.md), [ADR 006](docs/adr/006-cloud-run-webhook-and-backup.md)
- Results: [docs/metrics.md](docs/metrics.md) · Cost: [docs/cost-estimate.md](docs/cost-estimate.md)
- Terraform for the live and daily paths: [platform/](platform)

## Deploy from scratch

Everything runs in Cloud Shell, region europe-west3. Steps 1-3 reuse the
workshop Terraform; step 4 is this platform. Each folder needs its own
`terraform.tfvars` (copy the `.example` file and fill it in).

1. **Raw bucket** `<project-id>-raw`: as in session 1.

2. **Batch data** (dataset `freight`, tables `rates`, `bookings`, `schedules`):
   generate and upload the CSVs, then apply and load, as in
   [session 2](sessions/02-storing-data-in-the-cloud/workshop.md), steps 1-4:

   ```bash
   cd sessions/02-storing-data-in-the-cloud/starter
   terraform init && terraform apply
   ./load.sh        # expect 14,136 rates, 1,140 bookings, 1,261 schedules
   ```

3. **Air path** (topic `air-events`, table `air_events_raw`, its BigQuery
   subscription), as in
   [session 6](sessions/06-pub-sub-and-app-engine/workshop.md), steps 1-3:

   ```bash
   cd sessions/06-pub-sub-and-app-engine/starter
   terraform init && terraform apply
   ```

4. **This platform and Cloud Run webhook** (topic `ocean-events`,
   `ocean_events_raw`, views `events_clean` and `ops_live_status`, daily
   reliability query, alert, backup bucket and webhook):

   First create the Terraform state bucket as described in step 2 of this guide.

   Initialize Terraform and create the Artifact Registry repository and
   webhook secret:

   ```bash
   cd platform
   terraform init
   terraform apply -target=google_artifact_registry_repository.webhook \
     -target=google_secret_manager_secret.webhook_key
   ```

   Add a webhook key to Secret Manager:

   ```bash
   KEY=$(openssl rand -hex 32)
   printf '%s' "$KEY" | gcloud secrets versions add webhook-key --data-file=-
   ```

   Build and push the Cloud Run webhook image. Cloud Shell refuses direct
   `docker push`, so use Cloud Build:

   ```bash
   PROJECT_ID=$(gcloud config get-value project)
   gcloud builds submit services/webhook --region europe-west3 \
     --tag europe-west3-docker.pkg.dev/$PROJECT_ID/services/air-webhook:v1
   ```

   Finally, apply the complete Terraform configuration:

   ```bash
   terraform apply
   ```

5. **Send events** (each generator in its own Cloud Shell tab, from
   `event-generator/`, after `pip install -r requirements-sinks.txt`):

   ```bash
   PROJECT_ID=$(gcloud config get-value project)

   python3 -m generator stream --mode ocean --sink pubsub \
     --pubsub-topic projects/$PROJECT_ID/topics/ocean-events --rate 2 --count 1200

   python3 -m generator stream --mode ocean --sink pubsub \
     --pubsub-topic projects/$PROJECT_ID/topics/ocean-events \
     --rate 1 --count 600 --schema v2 --late 0.05 --duplicates 0.05

   URL=$(terraform -chdir=platform output -raw webhook_url)
   KEY=$(gcloud secrets versions access latest --secret=webhook-key)

   python3 -m generator stream --mode air --sink http \
     --http-url "$URL/events?key=$KEY" \
     --rate 2 --count 1200 --duplicates 0.05
   ```

6. **Check:** `SELECT * FROM freight.ops_live_status LIMIT 10` returns rows.

## Teardown

The platform costs almost nothing when idle, but to remove it completely:

1. Stop the generators (Ctrl+C in each tab).

2. Run `terraform destroy` in `platform/`. This removes the Cloud Run webhook,
   the secret, the backup bucket, the ocean topic, the raw ocean table and its
   data, the views, the scheduled query and the alert.

   Empty the backup bucket first:

   ```bash
   gcloud storage rm --recursive gs://<project-id>-backup-eu/**
   ```

   Then run:

   ```bash
   cd platform
   terraform destroy
   ```

   The Terraform state bucket stays. Delete it manually as the last step.

3. Run `terraform destroy` in
   `sessions/06-pub-sub-and-app-engine/starter`, then in
   `sessions/02-storing-data-in-the-cloud/starter`.

4. App Engine is disabled (Settings → Disable application); apps cannot be deleted.

**Freshness alert:** if the oldest unwritten message on `ocean-events-to-bigquery`
or `air-events-to-bigquery` is older than 1 minute (target: 2 minutes), Cloud
Monitoring emails me.

---

# Cloud Computing and Data Architectures — SRH Hamburg, Winter 2026

Over five weeks you build a freight-analytics data platform on Google Cloud, layer by layer, then redesign it and defend it at an architecture board.

Sessions run 16:30–19:00 in seminar room 1.4.

## Start here

1. Read the [course overview](COURSE_OVERVIEW.md)
2. [Set up Google Cloud](setup/gcp.md)
3. [Set up Databricks Free Edition](setup/databricks.md)
4. Fork this repo in session 3: your fork holds your own project, and it's what you hand in.

## Schedule

| # | Date | Session |
|---|---|---|
| 01 | 2026-11-16 | [Cloud architecture and GCP fundamentals](sessions/01-cloud-architecture-and-gcp-fundamentals) |
| 02 | 2026-11-18 | [Storing data in the cloud](sessions/02-storing-data-in-the-cloud) |
| 03 | 2026-11-20 | [Batch, streams and architecture patterns](sessions/03-batch-streams-and-architecture-patterns) |
| 04 | 2026-11-23 | [Docker and Kubernetes on GKE](sessions/04-docker-and-kubernetes-on-gke) |
| 05 | 2026-11-25 | [Kafka on GKE](sessions/05-kafka-on-gke) |
| 06 | 2026-11-30 | [Pub/Sub and App Engine](sessions/06-pub-sub-and-app-engine) |
| 07 | 2026-12-02 | [Dataflow](sessions/07-dataflow) |
| 08 | 2026-12-03 | [Spark on Dataproc](sessions/08-spark-on-dataproc) |
| 09 | 2026-12-04 | [Databricks](sessions/09-databricks) |
| 10 | 2026-12-09 | [Production readiness and project lab](sessions/10-production-readiness-and-project-lab) |
| 11 | 2026-12-10 | [Evolution brief](sessions/11-evolution-brief) |
| 12 | 2026-12-11 | [Redesign lab](sessions/12-redesign-lab) |
| 13 | 2026-12-14 | [Architecture board: shippers 1-3](sessions/13-architecture-board-shippers-1-3) |
| 14 | 2026-12-16 | [Architecture board: shippers 4-6](sessions/14-architecture-board-shippers-4-6) |
| 15 | 2026-12-18 | [Architecture board: shipper 7, then recap and AI foundations](sessions/15-recap-and-ai-foundations) |

## Repo layout

- `setup/` — account setup guides
- `sessions/` — one folder per session: slides, workshop, starter code, notes
- `project/` — brief, report template, marking criteria
- `architecture/` — reference architecture
- `event-generator/` — the shipment event generator used from session 2
