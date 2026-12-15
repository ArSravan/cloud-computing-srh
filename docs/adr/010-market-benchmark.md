# ADR 010: Daily benchmark, shown only on lanes with 5 or more shippers

## Status
Accepted

Date: 2026-12-15

## Context
Every shipper should see how its carriers perform against the average across
all shippers on the same lanes, refreshed daily. No shipper may learn anything
about another. A lane with only one or two shippers gives them away.

## Options considered
1. **Show every lane:** most useful, but on a lane with 2 shippers, the average
   and your own number reveal the other shipper's number.
2. **Show a lane only with at least 3 shippers:** better, but one large shipper
   can still dominate the average, so it nearly equals that shipper's number.
3. **Show a lane only with at least 5 shippers, and only if no shipper has more
   than half of the lane's shipments.**

## Decision
We chose **option 3**. A daily scheduled query at 05:15 (after the reliability
query at 05:00) writes lane_benchmark: one row per shipper, lane and carrier,
with the shipper's own on-time % and the market %. Rows for lanes that fail the
rule are not written at all. Each shipper sees only its rows (ADR 003).

## Consequences
- **Cost:** a few cents a month.
- **Freshness:** daily, as asked.
- **Complexity:** the rule lives in one query, with a test on a lane of 2.
- **What gets harder:** with few shippers at first, most lanes stay hidden;
  the benchmark grows in value as shippers join.