"""Promotes a model from test to prod, the governed way: gate first, then copy, record and label.

    python deploy/promote_model.py --candidate pw-test.gift_ml.lapse_risk_v1 \
        --prod-project pw-prod --approved-by "Priya (retention lead)" --reason "beats the champion on June to August"

What it does, in order, and it stops at the first failure:
  1. the gate (Chapter 11): the candidate must reach the minimum ROC AUC on the test weeks and be no worse than the
     model now in prod (if there is one), marked on the same rows;
  2. copies the candidate into <prod-project>.gift_ml.lapse_risk (the name prod scoring always reads);
  3. writes who, when, why and the scores into the model's description and labels, and appends a row to
     <prod-project>.gift_ml.model_approvals, which is never updated, only added to;
  4. if the candidate is registered in the Vertex AI Model Registry, moves the "champion" alias to its version.
In CI (Chapter 17) this runs only after a person approves the GitHub deployment; --approved-by comes from that approval.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import sys

import google.auth
from google.auth.transport.requests import AuthorizedSession
from google.cloud import bigquery

FLOOR, TOLERANCE = 0.70, 0.005
TEST = "(SELECT * EXCEPT (customer_id, snapshot_date, split) FROM `{test_table}` WHERE split = 'test')"


def auc(client, model, test_table):
    q = f"SELECT roc_auc FROM ML.EVALUATE(MODEL `{model}`, {TEST.format(test_table=test_table)})"
    return list(client.query(q).result())[0][0]


def main(a) -> int:
    client = bigquery.Client(project=a.prod_project, location=a.location)
    prod_model = f"{a.prod_project}.gift_ml.lapse_risk"
    candidate_auc = auc(client, a.candidate, a.test_table)
    try:
        champion_auc = auc(client, prod_model, a.test_table)
    except Exception:  # nothing in prod yet
        champion_auc = None
    print(f"candidate {a.candidate}: ROC AUC {candidate_auc:.3f}")
    print(f"prod model {prod_model}: " + (f"ROC AUC {champion_auc:.3f}" if champion_auc is not None else "none yet"))
    if candidate_auc < FLOOR:
        print(f"REFUSED: below the minimum ROC AUC of {FLOOR}")
        return 1
    if champion_auc is not None and candidate_auc < champion_auc - TOLERANCE:
        print("REFUSED: worse than the model in prod on the same test weeks")
        return 1

    job = client.copy_table(a.candidate, prod_model, job_config=bigquery.CopyJobConfig(write_disposition="WRITE_TRUNCATE"))
    job.result()
    now = dt.datetime.now(dt.timezone.utc)
    record = {"promoted_at": now.isoformat(timespec="seconds"), "candidate": a.candidate, "approved_by": a.approved_by,
              "reason": a.reason, "candidate_roc_auc": round(candidate_auc, 4),
              "replaced_roc_auc": None if champion_auc is None else round(champion_auc, 4)}
    model = client.get_model(prod_model)
    model.description = "Promoted " + json.dumps(record)
    model.labels = {"approved_by": re.sub(r"[^a-z0-9_-]", "_", a.approved_by.lower())[:63],
                    "promoted": now.strftime("%Y%m%d-%H%M")}
    client.update_model(model, ["description", "labels"])
    client.query(f"""CREATE TABLE IF NOT EXISTS `{a.prod_project}.gift_ml.model_approvals` (
        promoted_at TIMESTAMP, model STRING, candidate STRING, approved_by STRING, reason STRING,
        candidate_roc_auc FLOAT64, replaced_roc_auc FLOAT64)""").result()
    client.query(f"""INSERT `{a.prod_project}.gift_ml.model_approvals`
        VALUES (@t, @m, @c, @who, @why, @ca, @ra)""", job_config=bigquery.QueryJobConfig(query_parameters=[
        bigquery.ScalarQueryParameter("t", "TIMESTAMP", now), bigquery.ScalarQueryParameter("m", "STRING", prod_model),
        bigquery.ScalarQueryParameter("c", "STRING", a.candidate), bigquery.ScalarQueryParameter("who", "STRING", a.approved_by),
        bigquery.ScalarQueryParameter("why", "STRING", a.reason), bigquery.ScalarQueryParameter("ca", "FLOAT64", candidate_auc),
        bigquery.ScalarQueryParameter("ra", "FLOAT64", champion_auc)])).result()
    print(f"PROMOTED: {a.candidate} -> {prod_model}, approved by {a.approved_by}")

    if a.registry_model:
        creds, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/cloud-platform"])
        s = AuthorizedSession(creds)
        project, _, _ = a.candidate.partition(".")
        base = f"https://{a.location}-aiplatform.googleapis.com/v1/projects/{project}/locations/{a.location}/models"
        r = s.post(f"{base}/{a.registry_model}@{a.registry_version}:mergeVersionAliases", json={"versionAliases": ["champion"]})
        r.raise_for_status()
        print(f"registry: {a.registry_model} version {a.registry_version} is now 'champion'")
    return 0


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--candidate", required=True, help="project.dataset.model to promote")
    ap.add_argument("--prod-project", required=True)
    ap.add_argument("--test-table", required=True, help="project.dataset.table holding the split column and test rows")
    ap.add_argument("--approved-by", required=True)
    ap.add_argument("--reason", required=True)
    ap.add_argument("--registry-model", help="Vertex AI Model Registry model ID, to move the champion alias")
    ap.add_argument("--registry-version", default="1")
    ap.add_argument("--location", default="europe-west2")
    sys.exit(main(ap.parse_args()))
