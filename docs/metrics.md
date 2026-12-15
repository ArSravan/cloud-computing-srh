
# Launch Customer Metrics – SHP05 Vertex Auto Parts

## Customer targets

- Freshness: 2 minutes
- Ocean reliability: at least 65% on time
- Air reliability: at least 95% on time
- Monthly budget: $150

## Delay and reliability by lane

| Lane | Shipments | Avg delay (hours) | On-time % | Reliability target | Meets target? |
|---|---:|---:|---:|---:|---|
| Asia-North Europe (SGSIN → BEANR) | 18 | 62.3 | 44.4% | 65% | No |
| Transatlantic (NLRTM → USHOU) | 18 | 48.7 | 50.0% | 65% | No |
| Asia-North Europe (CNNGB → DEHAM) | 25 | 44.6 | 60.0% | 65% | No |
| Asia-Mediterranean (CNSHA → ITGOA) | 14 | 25.3 | 71.4% | 65% | Yes |
| Middle East-Europe (DXB → FRA) | 30 | 1.8 | 93.3% | 95% | No |
| Asia-Europe (HKG → AMS) | 31 | 3.3 | 96.8% | 95% | Yes |
| Asia-Europe (ICN → FRA) | 32 | 1.0 | 100.0% | 95% | Yes |

## Lanes missing reliability targets

The following four lanes do not meet the customer's reliability targets:

- SGSIN → BEANR: 44.4% on time against a 65% target.
- NLRTM → USHOU: 50.0% on time against a 65% target.
- CNNGB → DEHAM: 60.0% on time against a 65% target.
- DXB → FRA: 93.3% on time against a 95% target.

## Carriers serving underperforming lanes

| Lane | Mode | Carriers |
|---|---|---|
| SGSIN → BEANR | Ocean | HRZ, KST, BLC, ATL, NWL, ORS |
| NLRTM → USHOU | Ocean | HRZ, KST, BLC, NWL, ATL, ORS |
| CNNGB → DEHAM | Ocean | NWL, ATL, ORS, KST, HRZ, BLC |
| DXB → FRA | Air | AQL, MER, SKY, FAL |

All four underperforming lanes are served by multiple carriers. The three underperforming ocean lanes share the same six carriers, while the underperforming air lane is served by four different carriers.

## Freshness and events lost

| Measure | Ocean | Air | Target | Met? |
|---|---:|---:|---|---|
| Seconds behind (newest event, both generators at 2 a second) | 1 s | 2 s | 120 s | Yes |
| p95 end to end into BigQuery (last 30 min: 196 ocean, 286 air events) | 36 ms | 108 ms | 120 s | Yes |
| Seconds behind on the ops view during the load test (3 readings, about a minute apart) | 4 / 5 / 6 s | 4 / 5 / 6 s | 120 s | Yes |
| Events lost (messages in dead letters) | 0 | 0 | 0 | Yes |

Ops view: one look processed 29.57 KB and was billed 10 MB (the BigQuery minimum),
which matches the $2.50 a month line for one screen refreshing every minute.

Load test (15 Dec 2026): 28,200 ocean events at 45.4 a second and 10,203 air events at 6.3 a second, about 52 a second together. The course generator sends one HTTP request at a time, so air could not go faster.

## Cleaning (measured 15 Dec 2026, all raw messages kept so far)

| Step | Ocean | Air | Total |
|---|---:|---:|---:|
| Raw messages received | 32,468 | 16,128 | 48,596 |
| Without an event_id (dropped) | 0 | 1 | 1 |
| Duplicates (same event_id sent again, removed) | 27 | 278 | 305 |
| Distinct events | 32,441 | 15,849 | 48,290 |

Duplicates come from the generator's `--duplicates 0.05` option and from
Pub/Sub's at-least-once delivery. `events_clean` keeps the first copy of each
event_id. The 10 Dec table showed 0 duplicates because it counted after the
de-duplication; this count is taken from the raw tables.

## Reliability by carrier (table lane_carrier_reliability)

The lane averages above mix good and bad carriers. The daily scheduled query
works out the on-time % for each carrier on each SHP05 lane, using every
sailing or flight on that lane. On time = arrived no more than 24 hours late.

| Lane | Mode | Target | Carriers that meet it (on-time %) |
|---|---|---:|---|
| SGSIN -> BEANR | Ocean | 65% | NWL 100%, HRZ 100% |
| NLRTM -> USHOU | Ocean | 65% | HRZ 75%, BLC 75% |
| CNNGB -> DEHAM | Ocean | 65% | BLC 80%, KST 75% |
| CNSHA -> ITGOA | Ocean | 65% | ATL 80%, BLC 75%, ORS 75% |
| DXB -> FRA | Air | 95% | MER 100%, AQL 96.8%, SKY 96.8% |
| HKG -> AMS | Air | 95% | SKY 100% |
| ICN -> FRA | Air | 95% | MER 100%, AQL 96.8%, FAL 96.8%, SKY 96.8% |

## Conclusions

- Freshness: met with a wide margin (seconds against a 2-minute target).
- Reliability: every lane has at least one carrier that meets its target. If
  Vertex Auto Parts books those carriers, every lane can reach 65% (ocean) or
  95% (air).
- Weak spots: HKG -> AMS depends on one air carrier (SKY). If SKY has a bad month,
  that lane has no backup.
- Limit: ocean carriers have only 4 or 5 arrivals per lane, so one late ship
  moves the percentage by 20-25 points. The daily table should be watched
  as more arrivals come in.