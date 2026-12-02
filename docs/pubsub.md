# Session 6: Air events through Pub/Sub — SHP05 · Vertex Auto Parts

## Webhook
**URL:** https://cloud-computing-515018.ey.r.appspot.com

Good event (AIR):
```
HTTP/2 202
{"message_id":"23613136750658040"}
```

Bad event (OCEAN):
```
HTTP/2 400
{"error":"only AIR events are accepted here; send OCEAN events to Kafka"}
```

## Duplicates (step 6)
| messages | pubsub_message_ids | distinct_events |
|---|---|---|
| 401 | 401 | 383 |

**18 duplicates** (401 − 383). Each duplicate got its own Pub/Sub message ID, so Pub/Sub can't spot them; only `event_id` can. Pub/Sub delivers at least once, so readers must deduplicate on `event_id` (idempotency).

## Pub/Sub or Kafka for air events?
Keep Pub/Sub. Vertex's air lanes need 95% on time and 2-minute freshness on a $50/month budget. App Engine, Pub/Sub and BigQuery cost nothing when idle and need no servers to run, while Kafka would mean running brokers 24/7 for low air volume. Ordering keys keep each shipment's events in order, and `seek` gives replay, as long as retention is set up in advance (in Kafka, keeping the log is the default).