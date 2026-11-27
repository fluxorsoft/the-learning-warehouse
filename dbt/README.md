# The same silver and gold with dbt Core

The `dataform/` project's logic as a dbt Core project, run from your laptop. It reads the same bronze tables and
writes its own datasets, so it never clashes with the Dataform schedules:

| Layer | Dataset |
|---|---|
| Silver | `gift_dbt_silver` |
| Gold | `gift_dbt_gold` |
| Failing test rows (only when a test fails and you store failures) | `gift_dbt_tests` |

## Run it

```bash
cd dbt
python -m venv .venv                       # or: uv venv -p 3.11 .venv
.venv/bin/pip install -r requirements.txt  # Windows: .venv\Scripts\pip
gcloud auth application-default login      # dbt signs in as you
export DBT_PROJECT=<project>               # Windows PowerShell: $env:DBT_PROJECT = "<project>"
.venv/bin/dbt build --profiles-dir .       # models and tests: about a minute
```

`dbt build` creates every model, then runs its tests (unique keys, nulls, the label's values), in dependency order.
Run it again and the incremental models only merge what is new: silver re-reads the last 3 days of arrivals, gold
adds the weeks it does not have yet. After loading bronze again, use `dbt build --full-refresh`.

On a machine without application-default credentials, use an access token instead:

```bash
export DBT_GOOGLE_TOKEN=$(gcloud auth print-access-token)
.venv/bin/dbt build --profiles-dir . --target token
```

## Dataform and dbt side by side

| | Dataform (`dataform/`) | dbt Core (`dbt/`) |
|---|---|---|
| Where it runs | In Google Cloud, as a service account | Wherever you run it: a laptop, CI or a Cloud Run job |
| Schedules | Workflow configurations (hourly silver, weekly gold) | Not built in: cron, Cloud Scheduler with a Cloud Run job, or your orchestrator |
| Incremental model | `type: "incremental"` with `when(incremental(), ...)` | `materialized="incremental"` with `{% if is_incremental() %}` |
| Checks | `assertions` in each file's config | `data_tests` in the `.yml` files |
| Settings | `includes/constants.js`, `vars` | `vars` in `dbt_project.yml` |
| Cost | No licence; BigQuery compute | No licence; BigQuery compute |

The SQL is the same in both. Pick the one your team already knows.

## Scheduling

dbt Core has no scheduler: it runs when you run it. The main [README](../README.md#scheduling-dbt) lists the usual
ways to schedule it (cron, a Cloud Run job started by Cloud Scheduler, CI, an orchestrator, dbt Cloud); none is built
here.
