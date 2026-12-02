# Session 5: Kafka on GKE

## 1. Kafka Cluster Configuration

Created a Kafka cluster using Strimzi on Google Kubernetes Engine (GKE).

Kafka nodes: 3
Replication factor: 3
Minimum in-sync replicas: 2
Topic: ocean-events
Partitions: 3
Retention: 30 days
Persistent storage: 10 GB per node

## 2. Shipment Partitioning

My assigned shipper was SHP05 – Vertex Auto Parts.

Shipment ID: LIVE-SHP05-4f7020-000019

The shipment was assigned to partition 2.

The following events were observed:

- BOOKED
- GATE_IN
- LOADED
- DEPARTED
- ARRIVED
- DISCHARGED

All six events were stored in partition 2 because Kafka uses the shipment key to determine the partition. Using the same key ensures that events belonging to one shipment remain ordered within the same partition.

## 3. Consumer Groups and Lag

Created two consumer groups:

- ops-dashboard
- exec-report

The ops-dashboard group initially consumed 50 messages.

Before offset reset
Partition	Current Offset	Log End Offset	Lag
0	0	167	167
1	0	135	135
2	50	224	174

After waiting 30 seconds, the lag increased to 619 because the producer continued writing messages while the consumer was inactive.

After resetting offsets to earliest

Partition	Current Offset	Log End Offset	Lag
0	0	430	430
1	0	435	435
2	0	485	485

After rewinding by 10 minutes

Partition	Current Offset	Log End Offset	Lag
0	71	521	450
1	46	522	476
2	115	586	471

The consumer group was rewound by 10 minutes using --by-duration PT10M.

## 4. Broker Failure Experiment

Deleted Kafka broker pod freight-dual-1.

Topic description while broker 1 was down

Partition	Leader	Replicas	ISR
0	2	2,0,1	2,0
1	0	0,1,2	0,2
2	2	1,2,0	2,0

Broker 1 disappeared from the ISR lists. Partition 2 elected broker 2 as its new leader.

The producer continued sending messages, reaching 1,000 events in its logs.

This worked because the topic had a replication factor of 3 and a minimum in-sync replica count of 2. The remaining two synchronized brokers were sufficient to continue accepting writes.

Kubernetes automatically recreated broker 1, and all three replicas returned to the ISR.

## Stretch — SHP05 · Vertex Auto Parts

### 1. Two brokers down
Deleted `freight-dual-1` and `freight-dual-2`, then produced with `acks=all`:
```
Error: NOT_ENOUGH_REPLICAS
NotEnoughReplicasException: Messages are rejected since there are fewer in-sync replicas than required.
```
With `min.insync.replicas=2`, Kafka refuses a write it can't store on 2 disks. An error lets the producer retry. A write stored on only one disk could be lost without anyone knowing. After ~40 s, all partitions were back to `Isr: 0,1,2`.

### 2. Compacted topic `shipment-status`
Created with `cleanup.policy=compact`. Output after compaction:
```
SHP05-OCEAN-1   booked SGSIN-BEANR
SHP05-OCEAN-1   loaded SGSIN
SHP05-OCEAN-1   at-sea
SHP05-AIR-1     arrived FRA
SHP05-AIR-2     booked ICN-FRA
```
`SHP05-AIR-1` kept only its latest status. `SHP05-OCEAN-1` isn't compacted yet, because Kafka only compacts closed segments and its partition's segment is still open.
**Dashboard use:** current status per shipment without replaying history, for example which air shipments are on the way to a factory.

### 3. 3 → 6 partitions (`partition-test`)
| Key | 3 partitions | 6 partitions |
|---|---|---|
| SHP05-OCEAN-1 | 1 | 1 |
| SHP05-OCEAN-2 | 2 | **5** |
| SHP05-OCEAN-3 | 2 | 2 |
| SHP05-AIR-1 | 0 | 0 |
| SHP05-AIR-2 | 0 | **3** |
| SHP05-AIR-3 | 1 | 1 |

Partition = `hash(key) % partitions`, so 2 of the 6 keys moved. A moved key's old and new events sit on different partitions, so their order isn't guaranteed anymore.

### 4. Self-run vs managed
| | Self-run (Strimzi on GKE) | Managed (Google / Confluent / MSK) |
|---|---|---|
| Cost | Node + disks; 24/7 likely over our $50 budget | Service charge on top; small tiers cheap at low volume |
| Effort | We handle upgrades, failures, disks | Provider handles them |
| Control | Full | Limited, some lock-in |

**Choice:** managed. Reliability (95% on time for air lanes) matters more than control for a just-in-time customer.
