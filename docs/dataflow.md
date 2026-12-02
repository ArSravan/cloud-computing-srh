
# Session 7: Speed layer on Dataflow (SHP05 · Vertex Auto Parts)

## What the pipeline does
1. Reads ocean events from Kafka and air events from Pub/Sub.
2. Archives every raw message to the raw bucket, unchanged.
3. Parses each message and drops broken or incomplete ones.
4. Stamps each event with when it happened (event time).
5. Removes duplicates by `event_id` (remembered for 10 minutes).
6. Writes good events to `freight.live_events`.
7. Counts departures per port in 5-minute event-time windows into `freight.departures_by_port`.

## Freshness
Target: 2 minutes. Measured `seconds_behind`: 4-6 seconds.

## One change for Vertex
Write dropped messages to a dead-letter table instead of silently skipping them. For just-in-time factories, a missing air event could hide a production line that is about to stop.
