# ADR 009: Shipper API on Cloud Run with a limit per key at Cloud Armor

## Status
Proposed

Date: 2026-12-15

## Context
Larger shippers want their shipment status and carrier reliability in their
own systems. Each shipper must be authenticated and see only its own data,
and one shipper's heavy use must not slow the others. Every read is a
BigQuery query, billed at least 10 MB, so heavy use also costs money.

## Options considered
1. **API Gateway with API keys:** cheap, but its quotas count per Google Cloud
   project, not per key, so all 25 shippers would share one limit.
2. **Apigee:** a limit per shipper and much more, but far above the budget.
3. **Cloud Run API behind a load balancer with a Cloud Armor rate limit per
   API key** (the limit is counted on the key header).

## Decision
We chose **option 3**.

- Each shipper gets one API key; we keep only its hash in Secret Manager.
  The API finds the shipper from the key and always adds
  `WHERE shipper_id = @caller` itself; the caller can't choose a shipper.
- Cloud Armor allows 10 requests a minute per key; above that the shipper
  gets HTTP 429 and the others are not affected. Each query also has a
  maximum bytes billed.
- Endpoints: /shipments (from shipment_status), /reliability and /benchmark.
- Priority: later. Every shipper already has the ops view and Vertex gets its
  nightly file, so the API waits until month 2, or until a larger shipper asks.
  Its front door is a fixed cost of about $29 a month from the day it starts.

## Consequences
- **Cost:** about $25.50 a month shared (load balancer $18.25, Cloud Armor
  about $7) plus about $0.55 per shipper for its queries.
- **Freshness:** the API reads shipment_status, so it is as fresh as the ops
  view (about 1 minute).
- **Complexity:** one more service; a test checks shipper A's key never
  returns shipper B's rows.
- **What gets harder:** a shipper that needs more than 10 requests a minute
  needs a higher limit, which raises its cost; it would be priced separately.