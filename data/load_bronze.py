"""Loads data/out/*.parquet into the bronze dataset, replacing what is there.

    python data/load_bronze.py --project <project> [--location europe-west2] [--dataset gift_bronze]

Each table is partitioned by the time it arrived (as BigQuery would hold it from Datastream, a Pub/Sub
subscription, Kafka Connect or dlt) and never updated in place: bronze is append-only, the replay source.
Uses your gcloud application-default credentials (or GOOGLE_APPLICATION_CREDENTIALS).
"""

from __future__ import annotations

import argparse
from pathlib import Path

from google.cloud import bigquery

OUT = Path(__file__).resolve().parent / "out"
TABLES = {  # table: (partition column, cluster columns, description)
    "cdc_customers": ("ingested_at", ["customer_id"],
                      "Datastream (append-only) from the customers table in Cloud SQL: one row per change"),
    "events_web": ("publish_time", [], "Pub/Sub BigQuery subscription on the web-events topic: one row per message"),
    "kafka_orders": ("kafka_timestamp", ["key"],
                     "Kafka Connect BigQuery sink on topic retail.orders: one row per record"),
    "api_support_tickets": ("updated_at", ["customer_id"],
                            "dlt from the helpdesk API: one row per ticket version per load"),
}


def main(project: str, location: str, dataset: str, credentials=None) -> None:
    client = bigquery.Client(project=project, location=location, credentials=credentials)
    ds = bigquery.Dataset(f"{project}.{dataset}")
    ds.location, ds.description = location, "Bronze: append-only, every change as it arrived (tutorial data)"
    ds.labels = {"layer": "bronze", "tutorial": "feature-tables"}
    client.create_dataset(ds, exists_ok=True)
    for name, (part, cluster, description) in TABLES.items():
        config = bigquery.LoadJobConfig(
            source_format=bigquery.SourceFormat.PARQUET,
            write_disposition=bigquery.WriteDisposition.WRITE_TRUNCATE,
            time_partitioning=bigquery.TimePartitioning(type_=bigquery.TimePartitioningType.DAY, field=part),
            clustering_fields=cluster or None,
            destination_table_description=description)
        with open(OUT / f"{name}.parquet", "rb") as f:
            job = client.load_table_from_file(f, f"{project}.{dataset}.{name}", job_config=config)
        job.result()
        table = client.get_table(f"{project}.{dataset}.{name}")
        print(f"{dataset}.{name}: {table.num_rows:,} rows, {table.num_bytes / 1e6:.1f} MB")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--project", required=True)
    ap.add_argument("--location", default="europe-west2")
    ap.add_argument("--dataset", default="gift_bronze")
    a = ap.parse_args()
    main(a.project, a.location, a.dataset)
