# Impact of the evolution brief

Launch customer: SHP05 Vertex Auto Parts

Today's platform (docs/architecture/v1.md): a Cloud Run gateway for air
carriers, Pub/Sub topics ocean-events and air-events, BigQuery subscriptions
into raw tables (90 days) and recent tables (1 day), a shipment_status table
refreshed every minute, a raw archive in an EU multi-region bucket, dead
letters, alerts, and a daily reliability query. Designed for 64 events a
second, about $51 a month.

Design load for the redesign: 25 shippers, 4 x 64 = 256 events a second
(about 664 million events a month).

## Requirement by requirement

| Requirement | What it touches in today's platform | Keep, change, add or remove | Priority |
|---|---|---|---|
| 1. From one shipper to 25 | shipment_status, lane_carrier_reliability (SHP05 only today), raw tables, raw archive | **Keep** the shared topics and tables. **Add** a `shippers` list in Terraform, one Google group per shipper and row access policies on the four tables shippers read. Shippers never read raw tables. **Change** the reliability query to run for every shipper. **Change** the archive to keep files 28 days (not 90) and BigQuery time travel to 2 days, and **add** an offboarding script, so a leaving shipper is gone within 30 days (ADR 003) | now |
| 2. Cost per shipper | cost-estimate.md | **Add** a cost table at 25 shippers: shared and per-shipper parts, against $75 per shipper, plus the 26th shipper | now |
| 3. Staying up | Every service; region europe-west3 | **Keep**: Pub/Sub, Cloud Run and BigQuery already run across zones, so one zone going down doesn't stop the ops view. **Keep** the live archive in the EU multi-region (at most about 5 minutes of data lost if the region goes). **Add** a tested recovery runbook: about 3 hours to come back in europe-west4 (ADR 004) | now; faster region recovery: push back |
| 4. A bigger team | Terraform state (already in a bucket); one project; changes applied by hand from Cloud Shell | **Add** a staging project, a Cloud Build pipeline (plan on pull request, apply to staging on merge, apply to production after approval), production rights only for the pipeline, and docs/runbook.md for every alert (ADR 008) | now |
| 5. An API for shippers | shipment_status, lane_carrier_reliability | **Add** a Cloud Run API behind a load balancer with Cloud Armor: one API key per shipper, 10 requests a minute per key; the API always filters on the caller's shipper_id (ADR 009) | later: every shipper already has the ops view and Vertex gets its nightly file; the API is for larger shippers and adds a fixed $29 a month, so it is built in month 2, or sooner if a larger shipper asks |
| 6. A market benchmark | lane_carrier_reliability | **Add** a daily query lane_benchmark: each shipper's carriers against the average of all shippers on the lane, shown only when a lane has 5 or more shippers and no shipper has more than half its shipments (ADR 010) | now; most lanes stay hidden until enough shippers join |
| SHP05: daily at-risk list | shipment_status (ocean and air in one table), lane_carrier_reliability | **Add** a table port_airport_map and a daily query at_risk_ocean: open ocean shipments at risk, each with air lanes whose carriers meet 95% (ADR 005) | now |
| SHP05: nightly ERP file | shipment_status | **Add** a Cloud Run job started by Cloud Scheduler each night, the file format in one file in the repo, the SFTP key in Secret Manager, a fixed outgoing IP address (ADR 005) | now |

Removed: nothing from today's platform.

## Where the requirements pull against each other

- **Deleting a shipper within 30 days vs. keeping every raw message.** Archive
  files mix all shippers, so one shipper can't be cut out of them. Decision:
  every archive file deletes itself after 28 days, and BigQuery rows are
  deleted by a script (gone for good within 9 days, with time travel at 2 days).
  Cost: we can only replay the last 28 days from the archive; older history
  lives only in the BigQuery raw tables (90 days).
- **Surviving a region outage vs. the budget.** A live second copy of BigQuery
  in another region needs the Enterprise Plus edition, which costs more than the
  whole budget. Decision: the archive in the EU multi-region. Data lost: about
  5 minutes at most. Downtime: about 3 hours, close to the month's 3.6-hour
  allowance for 99.5%. We push back: a region outage may break the 99.5% promise
  for that month.
- **Benchmark vs. privacy.** More lanes shown is more useful, but a lane with
  1 or 2 shippers gives them away. Decision: show a lane only with 5 or more
  shippers and no shipper above half its shipments.
- **API heavy use vs. fairness and cost.** Every API call is a BigQuery query
  (billed at least 10 MB). Decision: 10 requests a minute per key at Cloud
  Armor; a shipper over the limit gets error 429, the others are not affected.

## Assumptions

- "Four times today's events" means 4 x the 64 events a second I designed for.
- Vertex's SFTP server accepts a key we keep in Secret Manager and only allows
  known IP addresses.
- Vertex accepts air lanes into Europe (FRA, AMS) as replacements for ocean
  arrivals in Antwerp, Hamburg and Genoa. Houston (USHOU) has no SHP05 air lane.