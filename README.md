# ml-in-sql: the labs for the BigQuery ML book

The hands-on labs for the first book in the Governed MLOps series (BigQuery ML), by Rakesh Gupta. An online gift
retailer's data arrives in BigQuery, becomes clean history and feature tables with Dataform or dbt, and trains
models in SQL that are gated, approved, served, watched and retrained.

Work in progress: chapter labs are added as the book is written. Private until the book is published.

## What is here so far

| Folder | Chapter | What it does |
|---|---|---|
| `data/` | 3 | generates two years of the retailer's data and loads it as bronze, shaped as Datastream, a Pub/Sub BigQuery subscription, Kafka Connect and dlt write it |
| `dataform/`, `deploy/` | 4, 6, 7 | bronze to silver to gold with Dataform, assertions, schedules |
| `dbt/` | 5, 6, 7 | the same silver and gold with dbt Core |

## Datasets the labs create

`gift_bronze`, `gift_silver`, `gift_gold`, `gift_assertions` (Dataform), `gift_dbt_silver`, `gift_dbt_gold` (dbt),
and later `gift_ml` for models and predictions.

## Quick start

```
python -m venv .venv && .venv/Scripts/pip install -r requirements.txt -r dbt/requirements.txt   # macOS/Linux: .venv/bin/pip
gcloud auth application-default login
python data/generate.py
python data/load_bronze.py --project <project>
python deploy/deploy_dataform.py setup --project <project>
python deploy/deploy_dataform.py run --project <project>
cd dbt && DBT_PROJECT=<project> dbt build --profiles-dir .
```

The data is invented; no record describes a real person or business. Code: Apache 2.0 (see LICENSE and NOTICE).
