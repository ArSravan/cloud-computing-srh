# ADR 002: Serverless ingest instead of Kafka and Dataflow

## Status
Accepted

Date: 2026-12-10

Note (11 Dec 2026): the budget was raised from $50 to $150 a month. The decision still holds; see docs/cost-estimate.md.

Note (15 Dec 2026): at list price with no free tiers and the design load of 64 events a second, the platform costs about $51 a month (docs/cost-estimate.md). The ops view now reads a table refreshed every minute instead of cleaning raw events on every look (ADR 007).

## Context
SHP05 Vertex Auto Parts needs data no more than 2 minutes old, 65% / 95% on-time
reliability per ocean / air lane, and a budget of $50 a month.

The platform built in the workshops (Kafka on GKE for ocean, Dataflow for the live
pipeline) met freshness, but my cost estimate put it at about $287 a month: about
$130 for the GKE node and about $150 for the Dataflow worker. Both run 24/7 whether
or not events arrive. That is almost 6 times the budget.

ADR 001 chose one streaming path (Kappa). That still holds; this ADR changes the
services that path runs on.

## Options considered
1. **Keep Kafka on GKE + Dataflow:** proven in the workshops, full replay log,
   but about $287 a month.
2. **Pub/Sub for both modes + Dataflow:** removes GKE, but the Dataflow worker
   alone is about $150 a month, still over budget.
3. **Pub/Sub for both modes + BigQuery subscriptions + SQL views:** Pub/Sub writes
   each message straight into a BigQuery table; the cleaning is done in views.
   Nothing runs all the time.

## Decision
We chose **option 3**, because it is the only option inside $50 a month, and it
still meets the 2-minute target.

The Dataflow cleaning rules moved into the `events_clean` view: parse, map partner
feed v2 fields, drop events with no shipment or time, and remove duplicates by
`event_id`.

## Consequences
- **Cost:** about $2-5 a month at SHP05's volume, since Pub/Sub, BigQuery
  subscriptions and queries are charged per use and mostly stay inside the free
  tiers. See docs/cost-estimate.md.
- **Freshness:** measured on 10 Dec 2026: ocean 2 seconds and air 3 seconds behind,
  against a 2-minute target.
- **Complexity:** less to run: no cluster, no Kafka, no streaming job to restart.
  The whole platform is in platform/ as Terraform.
- **What gets harder:**
  - No Kafka log to replay. The raw tables keep every message instead, so a fix
    to the cleaning is a change to the view, not a replay.
  - Pub/Sub keeps unread messages for 7 days at most, not Kafka's 30.
  - The views clean data each time they are queried. That is cheap at SHP05's
    size, but a larger shipper would need a scheduled job that saves the cleaned
    table instead.