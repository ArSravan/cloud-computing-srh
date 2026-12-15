# Cost estimate

Launch customer: SHP05 Vertex Auto Parts (budget $150 per month since 11 Dec 2026; was $50)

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
| GKE cluster fee | 1 zonal cluster | ~$73 (list price; the free tier no longer counts)|
| Dataflow live pipeline | 1 x e2-standard-2 streaming worker, 24/7, plus Streaming Engine | ~$150 |
| Pub/Sub, BigQuery, Cloud Storage | Air events, freight tables, raw archive | ~$5 |
| Cloud Monitoring | Dashboard and freshness alert | ~$2 |
| **Total** | | **~$360** |

## Platform: cost for a month at 64 events a second (list price, no free tiers)

The company runs after the free trial and free allowances have ended, so every
line is at list price (December 2026). Only the Google Cloud services the
platform uses are counted.

Design load: 64 events a second, about
166 million a month. Measured from the course generator: 73% ocean, 27% air,
about 350 bytes per event. Assumed: air carriers send batches of 100; one ops
screen refreshes every minute; up to 1 TiB of other queries a month.

| Component | Service | Plan | Monthly | Annual |
|---|---|---|---:|---:|
| Air gateway | Cloud Run + Artifact Registry + Cloud Build | request-based, batches of 100 | $3.50 | $42.00 |
| Messaging | Pub/Sub: 2 topics, 6 subscriptions (raw, recent, archive), dead letters | pay per use | $11.00 | $132.00 |
| Database storage | BigQuery: raw 90 days, recent 1 day, status table | logical storage | $4.75 | $57.00 |
| Live status refresh | BigQuery, every minute (~68 MB a run) | on-demand | $16.70 | $200.40 |
| Ops view | BigQuery, one screen every minute (10 MB minimum a read) | on-demand | $2.50 | $30.00 |
| Other queries | BigQuery, up to 1 TiB a month | on-demand | $6.25 | $75.00 |
| Raw archive | Cloud Storage EU multi-region, 90 days | Standard | $4.35 | $52.20 |
| Other storage | raw CSV bucket, Terraform state, build source | Standard | $0.10 | $1.20 |
| Scheduler | Cloud Scheduler, 1 job | per job | $0.10 | $1.20 |
| Security | Secret Manager (IAM: no charge exists) | pay per use | $0.15 | $1.80 |
| Monitoring | Cloud Monitoring: 4 alerts + Logging | pay per use | $1.85 | $22.20 |
| Cost control | Billing budget alerts at 50 / 90 / 100% | no charge exists | $0.00 | $0.00 |
| **Total** | | | **$51.25** | **$615.00** |

About **$0.31 per million events**. Each extra ops screen adds about $2.50.

## Against the budget ($150 a month)

- $51.25, about a third of the budget, leaving room for about 2.5x the load
  (most lines grow with events; the scheduler, secret and alerts don't).
- One-time costs: none.
- Biggest line: the minute refresh. Refreshing every 5 minutes would halve it
  but break the 2-minute freshness target on screen, so it stays at 1 minute.
- Not chosen: Dataflow (about $150 a month for what the refresh does for $17);
  Cloud Run with one request per event (about $50 instead of $3.50); App
  Engine (bills 15 idle minutes after every request).
- The GKE cluster and Kafka disks from sessions 4-5 are workshop leftovers,
  not part of this platform, so they are not in this estimate.

## Redesign: 25 shippers (estimate, December 2026 list prices)

Written on 11 Dec, before the paid-only rule and the 64 events a second design. It will be redone in part 2.

Assumptions: about 4x today's events in total; each shipper's ops view or API
queried every 5 minutes, all month; each query billed at the 10 MB minimum per
table, so 20 MB (measured: my ops view read 0.59 MB and was billed 20 MB).

| Part | Shared or per shipper | Per month, all 25 | Per shipper |
|---|---|---|---|
| Pub/Sub topics + BigQuery subscriptions | shared | ~$1 | $0.04 |
| Archive bucket (EU multi-region, 30 days) + its subscription | shared | ~$1 | $0.04 |
| App Engine webhook (more air traffic) | shared | ~$5 | $0.20 |
| Daily queries: reliability, benchmark, at-risk | shared | ~$1 | $0.04 |
| Cloud Monitoring alerts | shared | ~$2 | $0.08 |
| dev project (a small copy for testing) | shared | ~$5 | $0.20 |
| Terraform state bucket, GitHub Actions | shared | ~$0 | $0 |
| Ops view + API queries (see below) | per shipper | ~$21 | $0.84 |
| BigQuery storage | per shipper | ~$1 | $0.04 |
| API Gateway + Cloud Run API | per shipper | ~$5 | $0.20 |
| SHP05 only: Cloud Scheduler + Cloud Run job + Secret Manager | per shipper | ~$0.50 | (SHP05: $0.50) |
| **Total** | | **~$43** | **~$1.70** |

The biggest line, queries: 8,640 queries a month x 20 MB = about 170 GB per
shipper. 25 shippers = about 4.3 TB. The first 1 TB is free, so 3.3 TB x
$6.25 per TB = about $21.

### Against the budget

- About $1.70 per shipper per month on average, against $50. Even if every
  number here were 10 times too low, it would be about $17.
- Rounded up for safety; real usage should be checked in Billing after the
  first month.

### The 26th shipper

Only what it adds: its own queries (~$0.85, since the free 1 TB is already
used up), its storage (~$0.04) and its API calls (~$0.20). **About $1.10 a
month.** Shared parts don't grow, so each new shipper makes the average cheaper.