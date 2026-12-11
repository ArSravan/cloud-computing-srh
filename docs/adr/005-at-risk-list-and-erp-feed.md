# ADR 005: Daily at-risk list in SQL, nightly ERP file from a Cloud Run job

## Status
Accepted

Date: 2026-12-11

## Context
Vertex wants (1) every day, the ocean shipments at risk of arriving late, each
with air lanes that could replace it, and (2) every night, a file of every open
shipment's status in its ERP format, delivered to its SFTP server, with a
month's notice of format changes.

## Options considered
1. **At-risk list in Spark or Dataflow:** powerful, but brings back an
   always-on or per-run cluster for a small daily job.
2. **At-risk list as a daily BigQuery scheduled query:** ocean and air are
   already in events_clean, so one SQL query can join them.
3. **ERP file from a VM running cron:** simple, but a VM runs (and costs) all day
   and must be patched.
4. **ERP file from Cloud Scheduler + a Cloud Run job:** runs a few seconds a
   night, costs nothing in between.

## Decision
We chose **options 2 and 4**.

At-risk rule: an open ocean shipment is at risk if its latest event is DELAYED
or CUSTOMS_HOLD, or its carrier is below 65% on time on its lane. Replacement
air lanes come from a small table port_airport_map (for example DEHAM -> FRA,
BEANR -> AMS), keeping only air carriers at 95% or more.

ERP file: the Cloud Run job reads ops_live_status for SHP05's open shipments,
writes the file in Vertex's format, keeps a copy in Cloud Storage, and sends
it by SFTP. The password is in Secret Manager. The format lives in one file in
the repo, so a change is a pull request tested in dev within the month's notice.

## Consequences
- **Cost:** a few cents a month: one small query a day, one short job a night.
- **Freshness:** the list is daily and the file nightly, which is what Vertex asked for.
- **Complexity:** one small program (the job) to maintain, plus the port-to-airport table.
- **What gets harder:** USHOU (Houston) has no SHP05 air lane, so shipments
  there get no replacement until Vertex names one. If Vertex's SFTP server is
  down, the job retries and then alerts on-call.