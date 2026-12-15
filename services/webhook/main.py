"""Carrier gateway for air shipment events, on Cloud Run.

Airlines call POST /events with one event, or a batch of up to 500 events, as
JSON. The app checks the caller's key, checks every event, and publishes each
one to the Pub/Sub topic `air-events`, keyed by shipment ID so each shipment's
events stay in order. Batches keep the cost low: one request (and one log line)
for many events.
"""

import hmac
import json
import os

from flask import Flask, jsonify, request

PROJECT_ID = os.environ.get("GOOGLE_CLOUD_PROJECT")  # set by Terraform
TOPIC = os.environ.get("PUBSUB_TOPIC", "air-events")
WEBHOOK_KEY = os.environ.get("WEBHOOK_KEY", "")  # from Secret Manager, via Terraform
REQUIRED_FIELDS = ("event_id", "shipment_id", "event_type", "mode")
MAX_BATCH = 500

app = Flask(__name__)
_publisher = None


def publisher():
    """One Pub/Sub client per instance, created on first use."""
    global _publisher
    if _publisher is None:
        from google.cloud import pubsub_v1

        _publisher = pubsub_v1.PublisherClient(
            publisher_options=pubsub_v1.types.PublisherOptions(enable_message_ordering=True)
        )
    return _publisher


@app.get("/")
def health():
    return "carrier gateway is up\n"


def key_is_valid():
    """Airlines send the key in the X-Api-Key header. The course generator can't
    set headers, so it may send ?key=... instead (test use only)."""
    supplied = request.headers.get("X-Api-Key") or request.args.get("key", "")
    return bool(WEBHOOK_KEY) and hmac.compare_digest(supplied, WEBHOOK_KEY)


def problem(event):
    """Returns what is wrong with one event, or None if it is fine."""
    if not isinstance(event, dict):
        return "not a JSON object"
    missing = [field for field in REQUIRED_FIELDS if not event.get(field)]
    if missing:
        return f"missing fields: {', '.join(missing)}"
    # Ocean events have their own topic, ocean-events.
    if event["mode"] != "AIR":
        return "only AIR events are accepted here; send OCEAN events to ocean-events"
    return None


@app.post("/events")
def receive_events():
    if not key_is_valid():
        return jsonify(error="missing or wrong API key"), 401

    body = request.get_json(silent=True)
    events = body if isinstance(body, list) else [body]
    if not events or len(events) > MAX_BATCH:
        return jsonify(error=f"send 1 to {MAX_BATCH} events"), 400

    # Check the whole batch first: all or nothing, so a carrier can simply resend it.
    for number, event in enumerate(events):
        reason = problem(event)
        if reason:
            return jsonify(error=reason, event_number=number), 400

    client = publisher()
    topic_path = client.topic_path(PROJECT_ID, TOPIC)
    futures = []
    for event in events:
        futures.append((event["shipment_id"], client.publish(
            topic_path,
            json.dumps(event).encode(),
            ordering_key=event["shipment_id"],
            # Attributes travel with the message; subscribers can filter on them.
            event_type=event["event_type"],
            carrier=request.headers.get("X-Carrier", ""),
            schema_version=str(event.get("schema_version", "")),
        )))

    message_ids = []
    for key, future in futures:
        try:
            message_ids.append(future.result(timeout=10))
        except Exception as error:
            # After a failed publish, Pub/Sub pauses that ordering key so later
            # events can't overtake the failed one. Resume it, and let the caller retry.
            client.resume_publish(topic_path, key)
            app.logger.error("publish failed for %s: %s", key, error)
            return jsonify(error="could not publish, please resend the batch"), 503

    if isinstance(body, list):
        return jsonify(accepted=len(message_ids)), 202
    return jsonify(message_id=message_ids[0]), 202