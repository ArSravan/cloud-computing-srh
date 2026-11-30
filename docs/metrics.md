
# Launch Customer Metrics – SHP05 Vertex Auto Parts

## Customer targets

- Freshness: 2 minutes
- Ocean reliability: at least 65% on time
- Air reliability: at least 95% on time
- Monthly budget: $50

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

## Initial observations

- Three of the four ocean lanes miss the 65% reliability target.
- One of the three air lanes misses the 95% reliability target.
- Ocean shipments have significantly higher average delays than air shipments.
- The largest average delay is 62.3 hours on the SGSIN → BEANR lane.
- The customer has a freshness requirement of 2 minutes and a monthly budget of $50.

These metrics provide evidence for the architecture decision record (ADR).
