# ADR 001: Processing Pattern – Lambda or Kappa

- Customer: SHP05 – Vertex Auto Parts
- Decision: Kappa Architecture
- Status: Accepted (implementation changed by ADR 002)

Note (11 Dec 2026): the budget was raised from $50 to $150 a month. The decision still holds; see docs/cost-estimate.md.

## 1. Context

Vertex Auto Parts supplies automotive factories that operate using just-in-time production.

The company transports automotive parts by ocean and air freight. Shipments must be monitored to identify delays before they affect factory production.

The customer has three main targets:

| Target | Requirement |
|---|---|
| Freshness | 2 minutes |
| Ocean reliability | At least 65% on time on every ocean lane |
| Air reliability | At least 95% on time on every air lane |
| Monthly budget | $50 |

### Measured delay and reliability 

The measurements were calculated using the freight.bookings and freight.schedules tables for shipper SHP05.

The SQL calculates average arrival delay in hours and the percentage of shipments arriving within 24 hours of their planned arrival.

| Mode | Lane | Shipments | Average delay | On-time |
|---|---|---:|---:|---:|
| Ocean | SGSIN → BEANR | 18 | 62.3 hours | 44.4% |
| Ocean | NLRTM → USHOU | 18 | 48.7 hours | 50.0% |
| Ocean | CNNGB → DEHAM | 25 | 44.6 hours | 60.0% |
| Ocean | CNSHA → ITGOA | 14 | 25.3 hours | 71.4% |
| Air | DXB → FRA | 30 | 1.8 hours | 93.3% |
| Air | HKG → AMS | 31 | 3.3 hours | 96.8% |
| Air | ICN → FRA | 32 | 1.0 hours | 100.0% |

Three of the four ocean lanes fail the 65% reliability target. One of the three air lanes fails the 95% target.

The largest average delay is 62.3 hours on the SGSIN → BEANR ocean lane.

Air freight generally has much lower delays than ocean freight.

The 2-minute freshness target refers to how quickly new tracking events are processed and made available. It is separate from the measured arrival delays above.

## 2. Options considered

### Option A: Lambda Architecture

Lambda uses two separate processing paths:

- A streaming layer processes incoming shipment events in real time.
- A batch layer processes historical data and corrects or recalculates results.

For Vertex Auto Parts, this would provide live tracking for ocean and air shipments, with a separate batch pipeline for historical processing and reconciliation.

Advantages:

- Supports real-time shipment tracking.
- Batch processing can correct historical data.
- Provides an independent path for historical analysis.
- Can provide a backup processing approach for historical results.

Disadvantages:

- Two processing pipelines increase infrastructure and maintenance costs.
- More complicated to develop, test and monitor.
- Harder to justify within the $50 monthly budget.

### Option B: Kappa Architecture

Kappa uses one main streaming processing pipeline for incoming events.

For Vertex Auto Parts, ocean and air tracking events would enter the same streaming system. Shipment statuses would be updated continuously.

Historical data can be replayed through the same processing pipeline. Scheduled batch jobs can still be used for reporting and reconciliation without maintaining a second complete processing architecture.

Advantages:

- One main processing pipeline.
- Lower operational complexity.
- Better suited to the $50 monthly budget.
- Supports the 2-minute freshness target.
- Historical events can be replayed through the same processing logic.

Disadvantages:

- Historical replay can compete with live processing for resources.
- Reprocessing large amounts of data may be difficult.
- Requires reliable event storage and replay capabilities.
- A failure in the main pipeline can affect both ocean and air tracking.

## 3. Decision

### *Kappa Architecture is selected.*

The main reasons are the $50 monthly budget, the 2-minute freshness requirement and the need to monitor both ocean and air shipments.

Maintaining two complete processing pipelines using Lambda would increase infrastructure costs and operational complexity.

Kappa allows both ocean and air shipment events to use one common streaming architecture.

Scheduled batch jobs will be retained for historical reporting and reconciliation, but they will not form a second full processing pipeline.

The reliability results also show why live monitoring and delay alerts are important. Three ocean lanes and one air lane currently miss their reliability targets.

Kappa provides timely information to identify these problems, although processing architecture alone cannot guarantee carrier reliability or prevent shipment delays.

## 4. Consequences

### Positive consequences

- One primary processing pipeline reduces complexity.
- Live processing supports the 2-minute freshness target.
- Both ocean and air shipment events use the same architecture.
- Lower infrastructure overhead helps control the $50 monthly budget.
- Historical events can be replayed when corrections are needed.
- Live alerts can help identify delays on underperforming lanes.

### Negative consequences

- The streaming pipeline becomes critical to the system.
- A pipeline failure could affect both ocean and air tracking.
- Historical replay could compete with live events.
- Additional monitoring and event recovery mechanisms are required.
- The system can identify reliability problems but cannot directly guarantee improved carrier performance.

Target alignment

| Customer target | Architecture response |
|---|---|
| 2-minute freshness | Live event ingestion and streaming processing |
| 65% ocean reliability | Monitor each ocean lane against its 65% target |
| 95% air reliability | Monitor each air lane against its 95% target |
| $50 monthly budget | One primary processing pipeline instead of two complete pipelines |

Current reliability results:

- Ocean: 44.4%, 50.0%, 60.0% and 71.4%.
- Air: 93.3%, 96.8% and 100.0%.

The architecture supports monitoring these targets, but the measured results show that four lanes currently need improvement.

## 5. Final conclusion

Kappa is the most suitable processing pattern for Vertex Auto Parts because it balances freshness, operational complexity and cost.

The architecture prioritizes live shipment visibility while retaining scheduled batch processing for historical reporting and reconciliation.

The decision is based on the customer's $50 monthly budget, 2-minute freshness requirement and actual delay and reliability measurements across seven transportation lanes.