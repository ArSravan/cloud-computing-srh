# ADR 003: Shared tables with row access policies for 25 shippers

## Status
Accepted

Date: 2026-12-15

## Context
The platform grows from 1 to 25 shippers and about 4x the events (256 a
second). No shipper may see another's data. A leaving shipper's data must be
deleted within 30 days, wherever it is, including the raw archive. Adding a
shipper must be routine. The budget is $75 per shipper on average.

Today every event already carries shipper_id, and shipment_status already has
shipper_id as a column (clustered on it). The raw tables keep each message as
JSON text, and the archive files mix all shippers.

## Options considered
1. **One project per shipper:** strongest separation and easy deletion (delete
   the project), but 25 copies of every topic, table, alert and pipeline, and
   onboarding means building a new project.
2. **One dataset per shipper:** separate tables, but messages arrive mixed, so
   something must split them (a pipeline again), and every query exists 25 times.
3. **Shared tables, with a row access policy per shipper** on the tables
   shippers read. One set of topics and tables; BigQuery shows each shipper
   only its own rows, also through views.

## Decision
We chose **option 3**.

- Shippers read only four tables, each with a plain shipper_id column:
  shipment_status, lane_carrier_reliability, lane_benchmark, at_risk_ocean.
  Each has one row access policy per shipper (`shipper_id = 'SHPxx'`, granted
  to that shipper's Google group) and one for our ops team (`TRUE`).
  Raw, recent and archive data is never shared with shippers.
- Terraform holds a list `shippers`. Each entry creates the group's policies,
  its API key secret (ADR 009) and its reliability rows. Onboarding = one line
  in a pull request: about 1 hour including review and the pipeline run.
- Offboarding within 30 days, everywhere:
  - BigQuery: a script runs `DELETE ... WHERE shipper_id = 'SHPxx'` on every
    table (on the JSON field in raw tables). Dataset time travel is set to
    2 days (the minimum), plus 7 days fail-safe: gone for good within 9 days.
  - Archive bucket: files delete themselves after 28 days (was 90).
  - Dead letters 7 days, recent tables 1 day: they expire by themselves.
  - The script writes a log line per table, kept as proof of deletion.

## Consequences
- **Cost:** row access policies cost nothing. One offboarding DELETE scans the
  raw tables (about 700 GB at 90 days): about $4.50 each time.
- **Freshness:** unchanged; the policies don't slow the minute refresh.
- **Complexity:** a test in the pipeline logs in as a test shipper and checks
  it sees none of another shipper's rows.
- **What gets harder:**
  - Only the last 28 days can be replayed from the archive (was 90).
  - A mistake in the shipper list could expose data, so it needs review.
  - A shipper that wants its own encryption key or region needs option 1.