# Migration plan

From today's platform (v1, docs/architecture/v1.md) to the redesign
(v2, docs/architecture/v2.md), without losing data.

The idea: v2 adds parts next to v1. Events keep flowing into the same topics,
raw tables and archive the whole time, so nothing is copied or replayed.

## Phases

| Phase | What changes | What keeps running | How you know it worked | How you'd undo it |
|---|---|---|---|---|
| 1. Team foundations (week 1) | Staging project; Cloud Build triggers (plan on pull request, apply on merge, approval for prod); engineers lose write rights in prod | All of v1 | The pipeline's plan for prod shows **no changes**; a test change reaches staging first | Switch off the triggers; rights back to the owner |
| 2. Deletion rules (week 1) | Archive lifecycle 90 -> 28 days; dataset time travel 7 days -> 2 days; offboarding script, tested in staging on a fake shipper | All of v1 | Files older than 28 days are gone the next day; the fake shipper has 0 rows everywhere | Set the lifecycle and time travel back (no data lost: files only expire later) |
| 3. Shippers apart (week 2) | `shippers` list in Terraform; reliability for every shipper; row access policies on the four shared tables; groups per shipper | Ingest, refresh, ops view; SHP05 keeps working as shipper 1 | A test user for SHP05 sees only SHP05 rows; a test user for a fake shipper sees none; ops team sees all | Remove the shipper groups' access first, then drop the policies (revert one pull request); data is unchanged |
| 4. Vertex's asks (week 3) | port_airport_map, daily at_risk_ocean; nightly ERP job, first to a test SFTP server, then Vertex's | Everything above | The at-risk list checked by hand for one day; file rows = Vertex's open shipments in shipment_status | Pause the scheduled query or the Cloud Scheduler job |
| 5. Benchmark (week 4); API later (month 2, or when a larger shipper asks) | Load balancer, Cloud Armor, Cloud Run API; daily lane_benchmark | Everything above | Shipper A's key returns only A's rows; the 11th call in a minute gets 429; lanes with under 5 shippers have no rows | Delete the load balancer; drop the benchmark table |
| 6. Onboard shippers (weeks 4-26) | One line per shipper in `shippers`, through a pull request (about 1 hour) | Everything | The new shipper sees its own rows only | Remove the line and run the offboarding script |

**Riskiest step: phase 3, the row access policies.** As soon as a table has
one policy, anyone not named in a policy sees no rows. A wrong policy could
hide data from SHP05 (its ops view goes empty) or, worse, show it to the
wrong shipper. So: tried in staging first, tested with test users before and
after, the ops team's `TRUE` policy is created first, and it is undone by
revoking the shipper groups, then reverting one pull request.

## The data

- **What moves:** nothing. The raw tables, recent tables and archive keep
  receiving events throughout. New tables are filled by their own queries.
- **How you check nothing was lost:** after each phase, compare events per hour
  in the raw tables with the archive files, and check the dead-letter
  subscription shows 0 messages.
- **What is deleted, and when:** archive files older than 28 days, from
  phase 2 on (they are still in the BigQuery raw tables for 90 days). Nothing
  else in the live platform is deleted.

## Cost while you migrate

There is no period of paying for two platforms: v1 keeps running ($51.25 a
month at 64 events a second) and v2 parts are added to it. New monthly costs
start as each phase lands: staging and pipeline about $17 (phase 1), ERP file
about $5 (phase 4), API front door about $29 (phase 5). The rest grows with
shippers and events, up to about $312 a month at 25 shippers.