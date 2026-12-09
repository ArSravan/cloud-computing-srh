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

## What it would cost for a month in production

730 hours a month, approximate list prices for europe-west3 from the Google Cloud pricing pages.

| Part of your platform | What runs | Per month |
|---|---|---|
| Kafka + producers on GKE | 1 x e2-standard-4 node, 24/7 (about $0.17/h), plus disks | ~$130 |
| GKE cluster fee | 1 zonal cluster | $0 (free tier) |
| Dataflow live pipeline | 1 x e2-standard-2 streaming worker, 24/7, plus Streaming Engine | ~$150 |
| Pub/Sub, BigQuery, Cloud Storage | Air events, freight tables, raw archive | ~$5 |
| Cloud Monitoring | Dashboard and freshness alert | ~$2 |
| **Total** | | **~$287** |

## Against the budget

- Total per month against the budget: about $287 against $50, so over by about $237 (almost 6 times the budget). The budget's forecast email says the same.
- The most expensive parts are the two that run all the time: the GKE node for Kafka (~$130) and the Dataflow worker (~$150). They keep the operations view inside the 2-minute freshness target.
- What I'd change first: send ocean events through Pub/Sub like air, and write Pub/Sub straight into BigQuery with a BigQuery subscription instead of a Dataflow job. That removes the GKE node and the Dataflow worker, bringing the platform to roughly $5-15 a month while staying well inside 2 minutes.
- What Vertex Auto Parts would lose: the full Kafka log, so no Kappa-style replay of the whole history, and the Dataflow transforms (parsing, dropping bad events, the raw archive), which would have to move into BigQuery SQL.
