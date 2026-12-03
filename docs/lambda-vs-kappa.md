# Session 8: Lambda vs Kappa — carrier reliability per day

| | Lambda: batch job (Spark on Dataproc) | Kappa: replay (Dataflow) |
|---|---|---|
| How long to rebuild the table? | ~8 min (4 min cluster create + ~4 min Spark job) | ~6 min to replay the Kafka log + 10–15 min drain, ~20 min total |
| What does it cost to run? | One e2-standard-4 node for ~15 min, a few cents | One Dataflow worker for ~20 min, a few cents |
| How much code to maintain? | Separate batch path: Spark job + run-batch.sh, plus a cluster to manage | Reuses the session 7 streaming pipeline; only run-replay.sh (6 lines) + build-stream-table.sh |
| Do the tables match? | Yes for all 6 carriers × 3 days, but batch has one extra row (NULL carrier/date, 125 arrivals) | Same per-carrier numbers; no NULL row |

## Why the tables differ
Some events in the archive use `carrier_code` / `occurred_at` instead of
`carrier` / `event_time`. Spark reads every file as-is, so those events show up
with NULL carrier and date (125 arrivals). The streaming pipeline's
`parse_event` drops events without `event_time`, so the replay never sees them.
Same query, different data path, different result.

## My choice
Kappa for the launch customer. One codebase serves both live and rebuilds,
so the logic can't drift apart, and there's no cluster to run. The catch:
it only works while Kafka keeps the full log, and the stream silently drops
events with the other field names. Next step is to map
`carrier_code`/`occurred_at` in `parse_event` instead of dropping them.
