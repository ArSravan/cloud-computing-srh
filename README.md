
# SHP05 Vertex Auto Parts: freight platform

My individual project for Cloud Computing and Data Architectures (SRH Hamburg,
winter 2026). My launch customer is SHP05 Vertex Auto Parts:
data no more than 2 minutes old, 65% / 95% on time per ocean / air lane, $150 a month.

- Architecture: [docs/architecture/v1.md](docs/architecture/v1.md)
- Decisions: [ADR 001](docs/adr/001-processing-pattern.md), [ADR 002](docs/adr/002-serverless-ingest.md), [ADR 006](docs/adr/006-webhook-on-cloud-run.md), [ADR 007](docs/adr/007-status-table-refreshed-every-minute.md)
- Redesign for 25 shippers: [impact](docs/redesign/impact.md), [v2 architecture](docs/architecture/v2.md), [migration plan](docs/redesign/migration-plan.md), ADRs [003](docs/adr/003-multi-tenancy.md), [004](docs/adr/004-availability.md), [005](docs/adr/005-at-risk-list-and-erp-feed.md), [008](docs/adr/008-environments-and-pipeline.md), [009](docs/adr/009-shipper-api.md), [010](docs/adr/010-market-benchmark.md)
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

4. **This platform** (ocean topic and raw table, Cloud Run gateway with its key,
   raw archive, dead letters, recent tables, `shipment_status` refreshed every
   minute, views, daily reliability query and check, alerts):

   a. Create a versioned bucket for the Terraform state, then put its name in
      `platform/versions.tf` (`backend "gcs"`):

   ```bash
   PROJECT_ID=$(gcloud config get-value project)
   gcloud storage buckets create gs://$PROJECT_ID-tfstate --location=europe-west3 \
     --uniform-bucket-level-access
   gcloud storage buckets update gs://$PROJECT_ID-tfstate --versioning
   ```

   b. Create the image repository and the secret first, then add a key:

   ```bash
   cd platform
   terraform init
   terraform apply -target=google_artifact_registry_repository.services \
     -target=google_secret_manager_secret.webhook_key
   openssl rand -hex 24 | tr -d '\n' | gcloud secrets versions add webhook-key --data-file=-
   ```

   c. Build the gateway image with Cloud Build (Cloud Shell refuses `docker push`),
      and set the same tag as `webhook_image` in `terraform.tfvars`:

   ```bash
   cd ..
   gcloud builds submit services/webhook --region europe-west3 \
     --tag europe-west3-docker.pkg.dev/$PROJECT_ID/services/air-webhook:v2
   ```

   d. Apply everything, then the two settings on air resources that belong to the
      session 6 Terraform:

   ```bash
   cd platform
   terraform apply
   gcloud pubsub subscriptions update air-events-to-bigquery \
     --dead-letter-topic=events-dead-letter --max-delivery-attempts=5
   bq update --time_partitioning_expiration 7776000 freight.air_events_raw
   ```

   e. In the console: **Billing > Budgets & alerts**, a $150 budget with alerts at
      50, 90 and 100%. In BigQuery > Scheduled queries, open
      "SHP05 lane and carrier reliability" and click **Run transfer now** once.

   The minute refresh (`refresh-shipment-status`) runs all the time. When no events
   are sent, pause it: `gcloud scheduler jobs pause refresh-shipment-status --location europe-west3`
   (`resume` to start it again).

5. **Send events** (each generator in its own Cloud Shell tab, from
   `event-generator/`, after `pip install -r requirements-sinks.txt` in a virtual
   environment; activate it in every new tab, e.g. `source ~/gen/bin/activate`):

   ```bash
   PROJECT_ID=$(gcloud config get-value project)

   python3 -m generator stream --mode ocean --sink pubsub \
     --pubsub-topic projects/$PROJECT_ID/topics/ocean-events --rate 2 --count 1200

   python3 -m generator stream --mode ocean --sink pubsub \
     --pubsub-topic projects/$PROJECT_ID/topics/ocean-events \
     --rate 1 --count 600 --schema v2 --late 0.05 --duplicates 0.05

   URL=$(terraform -chdir=../platform output -raw webhook_url)
   KEY=$(gcloud secrets versions access latest --secret=webhook-key)

   python3 -m generator stream --mode air --sink http \
     --http-url "$URL/events?key=$KEY" \
     --rate 2 --count 1200 --duplicates 0.05
   ```

6. **Check:** `SELECT * FROM freight.ops_live_status LIMIT 10` returns rows.
   A batch works too: post a JSON list of up to 500 events; the answer is `{"accepted": n}`.

## Teardown

The platform costs almost nothing when idle, but to remove it completely:

1. Stop the generators (Ctrl+C in each tab).

2. Remove the dead letter from air-events-to-bigquery first, because its dead-letter topic is deleted in point 3:

   ```bash
   gcloud pubsub subscriptions update air-events-to-bigquery --clear-dead-letter-policy
   ```

3. Run `terraform destroy` in `platform/`. This removes the Cloud Run webhook,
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

4. Run `terraform destroy` in
   `sessions/06-pub-sub-and-app-engine/starter`, then in
   `sessions/02-storing-data-in-the-cloud/starter`.

5. App Engine is disabled (Settings → Disable application); apps cannot be deleted.

**Alerts:** Cloud Monitoring emails me when a message waits over 1 minute, when no events arrive for 15 minutes, when a message reaches the dead letters, and when a lane has no carrier meeting its target.

