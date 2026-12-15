# ADR 006: Air webhook on Cloud Run instead of App Engine

## Status
Accepted

Date: 2026-12-11

## Context
The company runs on paid plans only: no free tier, trial or allowance.
App Engine standard bills an instance for 15 minutes of idle time after each
request. Air events arrive spread over the day, so the instance would almost
never stop: about $27-37 a month for one F1 instance. The webhook also
accepted events from anyone who knew the URL.

## Options considered
1. **Keep App Engine:** no change, but about $27-37 a month and no key check.
2. **A small Compute Engine VM:** full control, but it runs 24/7, needs
   patching, and costs more than Cloud Run at this volume.
3. **Cloud Run with request-based billing:** the same Flask code in a
   container; billed only while a request is handled (rounded to 100 ms),
   scales to zero.

## Decision
Option 3. The webhook runs on Cloud Run (europe-west3, 0-2 instances), its
image is in Artifact Registry, and it checks an API key kept in Secret Manager.
Terraform: `platform/webhook.tf`.

## Consequences
- About $3.50 a month at 64 events a second, because carriers send batches of up to 500 events (one event per request would cost about $50 in requests, CPU time and log lines).
- Carriers must send the key in the `X-Api-Key` header. The `?key=` form exists
  only because the course generator cannot send headers; the key was rotated
  after testing.
- Cold start: the first request after a quiet period takes 1-2 seconds, well
  inside the 2-minute freshness target.
- App Engine is disabled, not deleted (App Engine apps cannot be deleted).