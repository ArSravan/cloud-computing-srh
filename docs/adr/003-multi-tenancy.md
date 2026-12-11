# ADR 003: Shared tables with row-level security for 25 shippers

## Status
Accepted

Date: 2026-12-11

## Context
The platform grows from 1 to 25 shippers with about 4x the events. No shipper
may see another's data, a leaving shipper's data must be deleted within 30 days,
and adding a shipper must be routine. The budget is now $50 per shipper on
average. Today every table holds SHP05 only, and the queries filter on SHP05.

## Options considered
1. **One project per shipper:** strongest separation, but 25 copies of every
   topic, table, alert and pipeline to run, and onboarding means a new project.
2. **One dataset per shipper:** separate tables, but the Pub/Sub messages
   arrive mixed, so something must split them (a pipeline again), and every
   view and query exists 25 times.
3. **Shared tables, with a row access policy per shipper:** one set of topics,
   tables and views. BigQuery shows each shipper's users only the rows with
   their shipper_id, including through views.

## Decision
We chose **option 3**. It keeps the serverless design from ADR 002 unchanged,
and the separation is enforced by BigQuery, not by our own query code.

- Terraform holds a list `shippers`. Each entry creates one row access policy
  per raw table and one group of users. Onboarding = one line in a pull request,
  about an hour including review.
- Offboarding: a script runs `DELETE ... WHERE shipper_id = '<id>'` on each raw
  table. BigQuery keeps deleted rows for at most 14 days (time travel plus
  fail-safe), so they are gone within 30. The archive bucket deletes files
  after 30 days by itself.

## Consequences
- **Cost:** almost nothing extra; policies are free. Shared costs are split
  25 ways (see docs/cost-estimate.md).
- **Freshness:** unchanged; the policies don't slow the 2-minute path.
- **Complexity:** one policy per shipper per table to keep correct. A test in
  the pipeline checks that a test shipper sees none of another's rows.
  Today shipper_id sits inside each message's JSON. A policy works most simply
  on a plain column, so the BigQuery subscriptions will also write shipper_id
  into its own column (to be tested in dev first).
- **What gets harder:**
  - A mistake in the shipper list could expose data, so changes to it need review.
  - A shipper that wants its own encryption key or region can't have one
    in shared tables; that shipper would need option 1.