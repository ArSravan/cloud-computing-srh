# ADR 004: Multi-zone managed services, plus a multi-region message copy

## Status
Accepted

Date: 2026-12-11

## Context
The ops view must be available 99.5% of each month (under 4 hours down). One
zone failing must not stop it. Losing the whole region europe-west3 may lose at
most 1 hour of data, and we must say how long recovery takes.

## Options considered
1. **Do nothing extra:** Pub/Sub, BigQuery, App Engine and Cloud Run already
   run across zones, so zone failures are covered. A region failure could
   lose the data written in the last hours.
2. **BigQuery cross-region replication:** a live copy in a second region with
   fast failover, but it needs a premium BigQuery edition, far over budget.
3. **Option 1 plus a Pub/Sub Cloud Storage subscription** writing every message
   to a bucket in the EU multi-region every few minutes.

## Decision
We chose **option 3**. Zone failures are handled by the managed services.
For a region failure, at most a few minutes of messages are lost (far under
1 hour). Recovery: run the same Terraform with region = europe-west4 and load
the archive files into the new raw tables. Estimate: 2 to 4 hours, to be
tested once in the dev project.

## Consequences
- **Cost:** a few dollars a month for bucket storage and the subscription.
- **Freshness:** unchanged while the region is up; during a region outage the
  ops view is down until recovery.
- **Complexity:** a recovery runbook to write and test.
- **What gets harder:** a region outage still means hours of downtime, which
  would use the whole month's 4-hour allowance. If the company needs faster
  recovery, option 2 is the upgrade, at a much higher cost.