# ADR 004: Multi-zone managed services, plus a live EU multi-region archive

## Status
Proposed

Date: 2026-12-15 (replaces the version of 2026-12-11)

## Context
The ops view must be available 99.5% of each month (at most 3.6 hours down).
One zone failing must not stop it. Losing the region europe-west3 may lose at
most 1 hour of data, and we must say how long recovery takes.

## Options considered
1. **Managed regional services only:** Pub/Sub, Cloud Run, Cloud Scheduler and
   BigQuery already run across zones in europe-west3, so a zone failure is
   covered. A region failure could lose the data not yet copied anywhere.
2. **BigQuery managed disaster recovery:** a live copy in a second region with
   fast failover. It needs the Enterprise Plus edition with a slot reservation
   running all month, which costs more than the whole $1,875 budget.
3. **Option 1 plus the raw archive** (already live since 12 Dec): Pub/Sub
   Cloud Storage subscriptions write every message to a bucket in the EU
   multi-region, a new file at least every 5 minutes.

## Decision
We chose **option 3**.

- Zone failure: handled by the managed services, no action needed.
- Region failure: at most about 5 minutes of messages are lost (the files not
  yet written), far under 1 hour.
- Recovery: the pipeline runs the same Terraform with region = europe-west4,
  points the gateway's address there, and loads the last day of archive files
  into the new recent tables so shipment_status is rebuilt. Target: about
  3 hours, practised once a quarter in the staging project.

## Consequences
- **Cost:** the archive is about $6 a month at 25 shippers (28 days).
- **Freshness:** unchanged while the region is up; during a region outage the
  ops view is down until recovery.
- **Complexity:** a recovery runbook in docs/runbook.md, tested in staging.
- **What gets harder:** a region outage uses most of the month's 3.6-hour
  allowance. We push back on promising faster recovery: it needs option 2,
  at a cost far above the budget. Older raw history (over 1 day) is reloaded
  later, after the ops view is back.