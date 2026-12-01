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