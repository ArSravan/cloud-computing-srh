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

## Redesign: 25 shippers (list price, no free tiers, December 2026)

Design load: 25 shippers, 4 x 64 = 256 events a second, about 664 million
events a month, same mix and size as today (73% ocean, 27% air, about 350
bytes). Event-driven lines are today's figures x 4. Each shipper has one ops
screen refreshing every minute and calls the API about every 5 minutes.

| Part | Service | Shared or per shipper | Per month |
|---|---|---|---:|
| Air gateway | Cloud Run + Artifact Registry + Cloud Build | shared | $14.00 |
| Messaging | Pub/Sub, 2 topics, 6 subscriptions, dead letters | shared | $44.00 |
| Database storage | BigQuery, raw 90 days, recent 1 day, status and daily tables | shared | $19.00 |
| Live status refresh | BigQuery, every minute (about 270 MB a run) | shared | $67.00 |
| Daily queries | reliability for all, benchmark, at-risk list | shared | $2.00 |
| Other queries | BigQuery, up to 4 TiB a month (engineers, checks) | shared | $25.00 |
| Raw archive | Cloud Storage EU multi-region, 28 days | shared | $6.00 |
| Other storage | raw CSV bucket, Terraform state, build source | shared | $0.50 |
| Scheduler | Cloud Scheduler, 2 jobs (refresh, ERP file) | shared | $0.20 |
| Secrets | Secret Manager, 27 secrets (gateway, SFTP, 25 API keys) | shared | $2.00 |
| Monitoring | Cloud Monitoring alerts + Logging | shared | $5.00 |
| Staging project | a small copy for testing (ADR 008) | shared | $15.00 |
| Pipeline | Cloud Build, about 300 build minutes | shared | $2.00 |
| API front door | load balancer $18.25 + Cloud Armor $7.25 (ADR 009) | shared | $25.50 |
| API service | Cloud Run | shared | $3.00 |
| **Shared subtotal** | | | **$230.20** |
| Ops view | BigQuery, 1 screen every minute, 10 MB minimum a read | per shipper: $2.50 | $62.50 |
| API queries | BigQuery, about 8,640 calls, 10 MB minimum each | per shipper: $0.55 | $13.75 |
| **Per-shipper subtotal (25 x $3.05)** | | | **$76.25** |
| ERP file | Cloud Run job + Cloud NAT + fixed IP + file bucket (ADR 005) | SHP05 only | $5.20 |
| **Total** | | | **$311.65** |

About $3,740 a year.

### Against the budget ($75 per shipper on average)

- **Average per shipper: $311.65 / 25 = $12.47**, about 17% of $75.
- SHP05 itself: its share of the shared parts ($9.21) + its own ($3.05) + the
  ERP file ($5.20) = **$17.46**.
- Biggest line: the minute refresh ($67). It keeps the 2-minute freshness
  target, so it stays. If the bill had to drop, the first cut would be the
  staging project's running time, then the API limit.
- Not chosen: BigQuery managed disaster recovery (Enterprise Plus, more than
  the whole budget); Apigee for the API (far over budget); one project per
  shipper (25 copies of every fixed cost).

### The 26th shipper

Shared parts that don't grow (front door, staging, pipeline, monitoring) stay
the same. The 26th shipper adds:

| What it adds | Per month |
|---|---:|
| Its share of event-driven parts (gateway, Pub/Sub, storage, refresh, archive: $150 / 25) | $6.00 |
| Its ops screen and API queries | $3.05 |
| Its API key secret | $0.06 |
| **Total** | **about $9.10** |

The average drops to about $12.34 per shipper, because the fixed shared parts
are split 26 ways.