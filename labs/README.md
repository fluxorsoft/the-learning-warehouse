# The labs, in order

Run them chapter by chapter. Each `.sql` file can be pasted into the BigQuery console, or run from a terminal with
`python tools/run_sql.py <file> --project <project>` (scripts with `DECLARE`/`ASSERT` run as one job). Times are what
the book measured in November 2026, on 10,000 customers.

`TEST` is your test project, `PROD` your prod project (from Chapter 17). Both in the same location (europe-west2 here).

| Chapter | Run | In | Takes |
|---|---|---|---|
| 1 | `ch01/facts.sql` (after Chapter 7) | TEST | seconds |
| 4 | `ch02/row_access.sql` (replace you@example.com) | TEST | seconds |
| 7 | `python data/generate.py`, then `python data/load_bronze.py --project TEST` | laptop, TEST | 1 min, 1.5 min |
| 8 | `python deploy/deploy_dataform.py setup --project TEST` (or `terraform apply`, then `... deploy --project TEST`), then `... run --project TEST` | TEST | 1 min, 2 to 3 min |
| 9 | `cd dbt && DBT_PROJECT=TEST dbt build --profiles-dir .` | TEST | under 1 min |
| 10 | `ch06/break.sql`, run Dataform and dbt, `ch06/fix.sql`, run both again | TEST | 5 min |
| 11 | `ch07/training_table.sql`, `ch07/leakage_test.sql`; then `leaky_training_table.sql`, `leakage_test_leaky.sql` | TEST | seconds |
| 12 | `ch08/split.sql`, `ch08/train.sql`, `ch08/evaluate.sql`; `ch08/leaky.sql` | TEST | 16 min, 3 min |
| 13 | `ch09/segment_input.sql`, `ch09/choose_k.sql` | TEST | 3 min |
| 14 | `ch10/series.sql`, `ch10/forecast.sql`, `ch10/forecast_xreg.sql` | TEST | 5 min |
| 15 | `ch11/weaker_model.sql`, `ch11/gate.sql` (stops: that is the point), `ch11/slices.sql` | TEST | 3 min |
| 16 | `ch12/this_week.sql`, `ch12/explain.sql` | TEST | 1 min |
| 17 | create `gift_ml` in PROD (Terraform does it); `python deploy/promote_model.py ...` (see the chapter) | TEST, PROD | 1 min |
| 18 | `ch14/choose_cutoff.sql`, `ch14/score.sql`; `python deploy/schedule_scoring.py --prod-project PROD --features-project TEST --run-now` (or `enable_weekly_scoring = true` in Terraform) | PROD | 2 min |
| 20 | `ch15/drift.sql`, `ch15/drift_broken_tracking.sql`, `ch15/performance.sql` | TEST | 2 min |
| 21 | `ch16/retrain.sql`, `ch16/gate_candidate.sql`, `ch16/compare_slices.sql`, `ch16/register_candidate.sql` | TEST | 6 min |
| 22 | a pull request with a typo (see the chapter); `deploy/setup_github_ci.sh` (or Terraform) to deploy from GitHub | GitHub | 1 min |
| 23 | the `INFORMATION_SCHEMA.JOBS_BY_USER` query in the chapter | TEST | seconds |
| 25 | `pipewright validate --root pipewright --env test` (needs Pipewright installed) | laptop | seconds |

The `chNN` folders keep the numbering of the book's first edition; the Chapter column is this edition's.

Files ending in `.out.txt` are what the book saw.

## What the labs create, and how to remove it

If you set up with Terraform, `terraform destroy` removes all of this except the Model Registry model and the Data
Lineage API (see the main README, "Tear it all down"). With the scripts, remove it by hand:

| What | Where | Remove with |
|---|---|---|
| datasets `gift_bronze`, `gift_silver`, `gift_gold`, `gift_assertions`, `gift_ml`, `gift_dbt_silver`, `gift_dbt_gold` | TEST | `bq rm -r -f TEST:<dataset>` |
| Dataform repository `gift-feature-tables` and its two schedules | TEST | the Dataform page in the console |
| service account `dataform-gift` | TEST | `gcloud iam service-accounts delete dataform-gift@TEST.iam.gserviceaccount.com` |
| Model Registry model `gift_lapse_risk` (three versions) | TEST | Vertex AI, Model Registry |
| dataset `gift_ml` (the promoted model, approvals, weekly lists) | PROD | `bq rm -r -f PROD:gift_ml` |
| scheduled query "weekly lapse scoring" and service account `gift-scoring` | PROD | BigQuery, Scheduled queries; then delete the account |
| Data Lineage API (if you turned it on) | both | `gcloud services disable datalineage.googleapis.com` |

The schedules are what cost money while you are away (pennies a week at this size). Pause or delete them first.
