# Impact of the evolution brief

Launch customer: SHP05 Vertex Auto Parts

Today's platform: Pub/Sub topics ocean-events and air-events, BigQuery
subscriptions into raw tables, views events_clean and ops_live_status, a daily
reliability query, one alert. See docs/architecture/v1.md.

## Requirement by requirement

| Requirement | What it touches in today's platform | Keep, change, add or remove | Priority |
|---|---|---|---|
| 1. From one shipper to 25 | Raw tables, events_clean, ops_live_status, reliability query (all filter on SHP05 today) | **Keep** Pub/Sub and BigQuery (they scale by themselves; 4x events is still small). **Add** a row access policy per shipper on the raw tables, a `shippers` list in Terraform, and a delete script per shipper. **Change** the reliability query to run for every shipper | now |
| 2. Cost per shipper | cost-estimate.md | **Add** a cost table per shipper at 25, and the cost of the 26th | now |
| 3. Staying up | Every service; region europe-west3 | **Keep**: Pub/Sub, BigQuery, App Engine and Cloud Run already run across several zones. **Add** a Pub/Sub Cloud Storage subscription that copies every message to a bucket in the EU multi-region within minutes, so a region outage loses well under 1 hour | now |
| 4. A bigger team | Terraform state in my Cloud Shell; one project; changes by hand | **Add** a dev project, Terraform state in a Cloud Storage bucket, a GitHub Actions pipeline (plan on pull request, apply on merge), and docs/runbook.md for every alert | now |
| 5. An API for shippers | ops_live_status, lane_carrier_reliability | **Add** a Cloud Run API behind API Gateway: one key and one quota per shipper; the API always filters on the caller's shipper_id | later: shippers can use the dashboard and the nightly file first; the API is only for larger shippers |
| 6. A market benchmark | lane_carrier_reliability | **Add** a daily query that compares each shipper's carriers with the average across all shippers, shown only for lanes with at least 5 shippers | later: with few shippers at first, most lanes would be hidden anyway |
| SHP05: daily at-risk list | events_clean (already has ocean and air together), lane_carrier_reliability | **Add** a small table port_airport_map and a daily query that writes at_risk_ocean | now |
| SHP05: nightly ERP file | ops_live_status | **Add** Cloud Scheduler, a Cloud Run job that writes the file and sends it by SFTP, and the SFTP password in Secret Manager | now |

Removed: nothing from today's platform. The old Kafka cluster and Dataflow job
are no longer part of the design (ADR 002).

## Where the requirements pull against each other

- **Deletion within 30 days vs. keeping every raw message.** The raw tables and
  the archive bucket hold many shippers together. Decision: delete a leaving
  shipper's rows from the raw tables with one DELETE per table (BigQuery keeps
  deleted data for at most 14 days: 7 days time travel plus 7 days fail-safe,
  so it is gone within 30). The archive bucket keeps files for 30 days only,
  so old files delete themselves. Cost: we can rebuild at most 30 days from the
  bucket; older history lives only in BigQuery.
- **Surviving a region outage vs. the budget.** Copying BigQuery to a second
  region continuously needs an expensive BigQuery edition. Decision: a cheap
  copy of every message in a multi-region bucket instead. Data loss stays far
  under 1 hour, but coming back takes a few hours (rebuild in another region
  with Terraform and reload), not minutes.
- **Benchmark vs. privacy.** More lanes shown is more useful, but a lane with
  1 or 2 shippers gives them away. Decision: show a lane only when at least 5
  shippers use it.
- **API heavy use vs. fairness and cost.** Decision: a quota per shipper at
  the gateway, so one shipper hitting its limit gets an error and the others
  are not affected.

## Assumptions

- "Four times today's events" means about four times the generator's volume.
- Vertex's SFTP server accepts a key or password we keep in Secret Manager.
- Vertex accepts air lanes into Europe (FRA, AMS) as replacements for ocean
  arrivals in Antwerp, Hamburg and Genoa. Houston has no SHP05 air lane today.