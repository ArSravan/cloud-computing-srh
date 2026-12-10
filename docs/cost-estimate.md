# Cost estimate

Launch customer: SHP05 Vertex Auto Parts (budget $50 per month)

## What you've spent so far

From Billing -> Reports: project cloud-computing-515018, 16 Nov - 9 Dec 2026, grouped by Service, free-trial credits unticked. The billing account is in euros; EUR is close enough to USD here.

| Service | Spent so far | What it was |
|---|---|---|
| Compute Engine | EUR 5.21 | GKE node VM (e2-standard-4) whenever node_count = 1, plus the Dataproc VM in session 8 |
| Kubernetes Engine | EUR 0.00 (EUR 21.39 usage, covered by the GKE free tier) | Cluster management fee for one zonal cluster |
| Dataflow | EUR 0.33 | Streaming job freight-live and the replay job, 1 x e2-standard-2 worker |
| Dataproc | EUR 0.00 (its VM is billed under Compute Engine) | Single-node Spark cluster, about 15 minutes |
| BigQuery | EUR 0.00 | Freight tables and queries, inside the free tier |
| Cloud Storage | EUR 0.04 | Raw archive, Dataflow temp/staging, Dataproc bucket |
| Pub/Sub | EUR 0.00 | Air events topic, inside the free tier |
| App Engine | not used | - |
| Cloud Monitoring | EUR 0.27 | Metrics for the dashboard and the freshness alert |
| Networking | EUR 0.00 (EUR 2.24 usage, offset by savings) | Traffic between services |
| **Total** | **EUR 5.85** | Paid by free-trial credits |

The workshops set the node to 0 and drained the jobs after every session, so this is a few hours per session, not a full month.

## Old platform (Kafka + Dataflow): cost for a month in production

730 hours a month, approximate list prices for europe-west3 from the Google Cloud pricing pages.

| Part of your platform | What runs | Per month |
|---|---|---|
| Kafka + producers on GKE | 1 x e2-standard-4 node, 24/7 (about $0.17/h), plus disks | ~$130 |
| GKE cluster fee | 1 zonal cluster | $0 (free tier) |
| Dataflow live pipeline | 1 x e2-standard-2 streaming worker, 24/7, plus Streaming Engine | ~$150 |
| Pub/Sub, BigQuery, Cloud Storage | Air events, freight tables, raw archive | ~$5 |
| Cloud Monitoring | Dashboard and freshness alert | ~$2 |
| **Total** | | **~$287** |

## New platform (serverless): cost for a month in production

Approximate list prices from the Google Cloud pricing pages (December 2026).
SHP05 is small: 168 shipments in the data (see docs/metrics.md), about 10 events each.
Measured on 10 Dec: my ops view query read 0.59 MB (20 MB billed, the minimum).

| Part | How it is charged | Per month |
|---|---|---|
| Pub/Sub topics `ocean-events`, `air-events` | $40 per TiB, first 10 GiB free | $0 (well under 10 GiB) |
| BigQuery subscriptions | $50 per TiB written | under $0.10 |
| BigQuery storage (raw tables, freight tables) | first 10 GiB free | $0 |
| Ops view queries | $6.25 per TiB, first 1 TiB free. One query every 5 minutes, all month: 8,640 x 20 MB = about 170 GB | $0 |
| Daily reliability query | 30 runs on small tables | $0 |
| App Engine webhook | standard environment free tier | $0 |
| Cloud Monitoring (alert + budget) | | ~$0-2 |
| **Total** | | **~$2-5**, rounded up for safety |

## Against the budget

- New platform: about $2-5 a month against $50, so inside the budget with a
  large margin. The old platform was about $287.
- Where the saving comes from: nothing runs all the time. The GKE node (~$130)
  and the Dataflow worker (~$150) are gone; every remaining part is charged
  per use.
- What could push it up: a much bigger shipper, or the ops view queried far
  more often, because the views read the last 30 days of raw events each time.
  The fix would be a scheduled query that saves the cleaned data as a table.
- To actually reach this number, the old resources from sessions 4-7 (GKE
  cluster, Kafka disks, Dataflow job) must be deleted, not just scaled down.