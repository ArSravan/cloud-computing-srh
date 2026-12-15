# ADR 005: Daily at-risk list in SQL, nightly ERP file from a Cloud Run job

## Status
Proposed

Date: 2026-12-15 (replaces the version of 2026-12-11)

## Context
Vertex wants (1) every day, the ocean shipments at risk of arriving late, each
with air lanes that could replace it, combining ocean and air data, and
(2) every night, a file of every open shipment's status in its ERP format,
delivered to its SFTP server, with a month's notice of format changes.

## Options considered
1. **At-risk list in Dataflow or Spark:** powerful, but brings back a cluster
   for one small daily job.
2. **At-risk list as a daily BigQuery scheduled query:** ocean and air status
   are already in one table, shipment_status, so one query can combine them.
3. **ERP file from a VM running cron:** simple, but runs and costs all day
   and must be patched.
4. **ERP file from a Cloud Run job started by Cloud Scheduler:** runs about a
   minute a night, costs nothing in between.

## Decision
We chose **options 2 and 4**.

At-risk list (daily at 06:00, table at_risk_ocean): an open ocean shipment is
at risk if its latest event is DELAYED or CUSTOMS_HOLD, or delay_hours > 0,
or its carrier is below 65% on time on that lane. Each row lists replacement
air lanes from a small table port_airport_map (BEANR -> AMS, DEHAM -> FRA,
ITGOA -> FRA), keeping only air carriers at 95% or more. Shipments to Houston
are listed with "no air lane" until Vertex names one.

ERP file (nightly at 01:00): the Cloud Run job reads Vertex's open shipments
from shipment_status, writes the file using the format in
services/erp-export/format.yaml, keeps a copy in Cloud Storage for 30 days,
and sends it by SFTP with a key from Secret Manager. It leaves through Cloud
NAT with one fixed IP address, so Vertex can allow it. A format change is a
pull request to format.yaml, tested in staging within the month's notice.

## Consequences
- **Cost:** about $5.20 a month, almost all the fixed IP and Cloud NAT.
- **Freshness:** the list is daily and the file nightly, which is what Vertex
  asked for.
- **Complexity:** one small program (the job) and the port-to-airport table.
- **What gets harder:** if Vertex's SFTP server is down, the job retries
  3 times and then alerts on call; Vertex gets the file late that day.