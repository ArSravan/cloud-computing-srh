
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

## Observations from the lane data.

## Freshness (measured 10 Dec 2026)

Query: newest event_time per mode in freight.events_clean, for SHP05, while the
generators were running.

| Mode | Seconds behind | Target | Meets target? |
|---|---:|---:|---|
| Ocean | 2 | 120 | Yes |
| Air | 3 | 120 | Yes |

## Cleaning (measured 10 Dec 2026)

| Step | Events |
|---|---:|
| Raw messages received (ocean + air) | 1204 |
| Dropped as invalid | 16 |
| Duplicates removed | 0 |
| Clean events | 1188 |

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