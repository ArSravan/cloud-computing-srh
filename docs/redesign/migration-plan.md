# Migration plan

From today's platform (v1, docs/architecture/v1.md) to the redesign
(v2, docs/architecture/v2.md), without losing data.

The idea: v2 adds parts next to v1. Events keep flowing into the same topics
and raw tables the whole time, so nothing has to be copied or replayed.

## Phases

| Phase | What changes | What keeps running meanwhile | How you know it worked | How you'd undo it |
|---|---|---|---|---|
| 1. Team foundations (week 1) | Terraform state moves to a bucket (`terraform init -migrate-state`); dev project created; GitHub Actions runs plan on pull requests and apply on merge | All of v1, untouched | `terraform plan` in the pipeline shows **no changes** for prod; a test change reaches dev first | Copy the state file back; the pipeline is just switched off |
| 2. Safety copy (week 1) | Cloud Storage subscriptions on both topics write to the EU archive bucket (30-day lifecycle) | All of v1 | Messages per hour in the bucket = rows per hour in the raw tables | Delete the two subscriptions; the raw tables never stopped |
| 3. Shippers apart (weeks 2-3) | shipper_id column and row access policies on the raw tables; `shippers` list in Terraform; reliability query for every shipper; delete script | Ingest and views; SHP05 keeps working as shipper 1 | A test user for SHP05 sees only SHP05 rows; a test user for a fake shipper sees none | Drop the policies (Terraform revert); data is unchanged |
| 4. SHP05 features (weeks 3-4) | port_airport_map, daily at_risk_ocean query; nightly Cloud Run job, first to a test SFTP server, then Vertex's | Everything above | At-risk list checked by hand for one day; file rows = open SHP05 shipments in ops_live_status | Pause the scheduled query or the Cloud Scheduler job |
| 5. Onboard shippers (weeks 4-26) | One line per shipper in `shippers`, through a pull request | Everything | New shipper sees its own data only | Remove the line and run the delete script |
| 6. API and benchmark (when 5+ shippers share lanes) | API Gateway + Cloud Run API; daily lane_benchmark query | Everything | Shipper A's key returns only A's data; lanes with under 5 shippers are hidden | Remove the gateway; drop the benchmark table |

**Riskiest step:** phase 3, the row access policies. A wrong policy could
hide data from SHP05 (it stops working) or show it to the wrong shipper.
That's why it is tried in dev first, tested with test users before and after,
and undone by reverting one pull request.

## The data

- **What moves, and how:** nothing moves. The raw tables stay where they are
  and keep receiving events. The new shipper_id column is filled for old rows
  with one UPDATE that reads it from the JSON.
- **How you check nothing was lost:** compare rows per hour in the raw tables
  before and after each phase, and against the archive bucket from phase 2 on.
- **What you delete, and when:**
  - A leaving shipper: the delete script removes its rows from every raw table
    within days; BigQuery fully removes them within 14 days; archive files
    expire after 30 days.
  - The old session 7 raw archive and the Kafka cluster are no longer used;
    they are deleted after phase 2, once the new archive is proven.

## Cost while you migrate

v1 and v2 are mostly the same services, so there's no period of paying for two
platforms. The extra cost is the dev project and the archive bucket, about
$5-10 a month from phase 1 on, already included in the cost at 25 shippers.