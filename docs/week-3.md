
# Freight Lakehouse Report

## 1. Lambda and Kappa

Lambda architecture uses two processing paths: batch processing for historical data and streaming for real-time events.

Kappa architecture uses a single streaming pipeline to process both new and replayed historical events. This simplifies data processing.

## 2. Model Comparison

We compared two machine-learning models: one using carrier information and another using only trade-lane information.

| Metric | Carrier | Lane-only |
|---|---:|---:|
| Test Accuracy | 71.92% | 57.73% |
| ROC-AUC | 81.39% | 52.24% |
| F1 Score | 73.34% | 42.26% |

The carrier model performed better, showing that carrier information helps predict shipment reliability more accurately than trade-lane information alone.

## 3. What Gold Adds

The Medallion Architecture has three layers:

- **Bronze:** Raw data.
- **Silver:** Cleaned and validated data.
- **Gold:** Business-ready data, metrics and reports.

Gold makes the data useful for business decisions and carrier performance analysis.

## 4. Lakehouse and BigQuery

BigQuery is a cloud data warehouse for SQL analytics. Databricks Lakehouse supports data engineering, batch and streaming processing, and machine learning.

Together, they help transform raw freight data into useful insights and predictions.
