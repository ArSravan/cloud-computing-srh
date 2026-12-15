# ADR 007: Status table refreshed every minute

## Status
Accepted

Date: 2026-12-14

## Context
Design load: 64 events a second (about 166 million a month). The ops view
`ops_live_status` read 30 days of raw events on every look: about 70 GB, so a
screen refreshing every minute would cost thousands of dollars a month.
Freshness on screen must stay under 2 minutes.

## Options considered
1. **View over raw events (as before):** simplest, but about 70 GB per look.
2. **BigQuery scheduled query into a table:** cheap, but runs at most every
   5 minutes, so the screen could be 5 minutes old: breaks the target.
3. **Dataflow keeping a summary table:** fresh within seconds, but about
   $150 a month for one worker running all the time.
4. **Cloud Scheduler calls a BigQuery procedure every minute:** it merges the
   last 5 minutes from small hourly-partitioned "recent" tables into
   `shipment_status` (one row per shipment).

## Decision
Option 4. Terraform: `platform/live_status.tf`.

## Consequences
- About $17 a month for the refresh and $2.50 per ops screen.
- On screen, data is at most about 60-90 seconds old by design (one refresh a
  minute); measured 4-6 seconds during the load test. 45 refreshes ran in
  44 minutes, none missed, about 27 MB billed each.
- A second BigQuery subscription per topic (about $2.60 a month) feeds the
  recent tables; they keep 1 day, the raw tables 90 days.
- If a refresh fails, the next one a minute later catches up, because each run
  reads the last 5 minutes.