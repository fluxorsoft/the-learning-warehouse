"""Schedules the weekly scoring (labs/ch14/score.sql) as a BigQuery scheduled query in the prod project, running as a
service account that can do only this job.

    python deploy/schedule_scoring.py --prod-project <prod> --features-project <project with gift_gold> [--run-now]

It creates (safe to repeat):
  - the service account gift-scoring, with BigQuery Job User on the prod project, write access to prod gift_ml and
    read access to gift_gold in the features project; nothing else;
  - a scheduled query "weekly lapse scoring", every Monday 06:00 UTC (after the gold features, built at 04:00 London);
--run-now starts one run immediately and waits for it. New grants can take a few minutes to apply: if the first run
says "The transfer user is not valid", wait and run with --run-now again.
Uses your application-default credentials; you need to be able to create service accounts and grant roles.
"""
from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

import google.auth
from google.auth.transport.requests import AuthorizedSession
from google.cloud import bigquery

HERE = Path(__file__).resolve().parent
SA_ID, NAME, SCHEDULE = "gift-scoring", "weekly lapse scoring", "every monday 06:00"


def grant_dataset(client, dataset_id, role, sa):
    ds = client.get_dataset(dataset_id)
    entries = list(ds.access_entries)
    if not any(e.entity_id == sa and e.role == role for e in entries):
        entries.append(bigquery.AccessEntry(role, "userByEmail", sa))
        ds.access_entries = entries
        client.update_dataset(ds, ["access_entries"])
    print(f"dataset {dataset_id}: {role.lower()} for {sa}")


def main(a) -> int:
    creds, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/cloud-platform"])
    s = AuthorizedSession(creds)
    p = a.prod_project
    sa = f"{SA_ID}@{p}.iam.gserviceaccount.com"
    for api in ("bigquerydatatransfer.googleapis.com", "iam.googleapis.com"):
        s.post(f"https://serviceusage.googleapis.com/v1/projects/{p}/services/{api}:enable").raise_for_status()
    r = s.get(f"https://iam.googleapis.com/v1/projects/{p}/serviceAccounts/{sa}")
    if r.status_code == 404:
        s.post(f"https://iam.googleapis.com/v1/projects/{p}/serviceAccounts",
               json={"accountId": SA_ID, "serviceAccount": {"displayName": "Weekly lapse scoring"}}).raise_for_status()
        time.sleep(10)
    print("service account", sa)
    # project role: run jobs in prod (and pay for them)
    pol = s.post(f"https://cloudresourcemanager.googleapis.com/v1/projects/{p}:getIamPolicy", json={}).json()
    member, role = f"serviceAccount:{sa}", "roles/bigquery.jobUser"
    b = next((x for x in pol.setdefault("bindings", []) if x["role"] == role), None)
    if b is None:
        pol["bindings"].append({"role": role, "members": [member]})
    elif member not in b["members"]:
        b["members"].append(member)
    s.post(f"https://cloudresourcemanager.googleapis.com/v1/projects/{p}:setIamPolicy", json={"policy": pol}).raise_for_status()
    print(f"project {p}: {role} for {sa}")
    # the Data Transfer Service's own agent must be allowed to act as the account (not automatic in new projects)
    number = s.get(f"https://cloudresourcemanager.googleapis.com/v1/projects/{p}").json()["projectNumber"]
    s.post(f"https://serviceusage.googleapis.com/v1beta1/projects/{p}/services/bigquerydatatransfer.googleapis.com"
           ":generateServiceIdentity", json={})
    agent = f"serviceAccount:service-{number}@gcp-sa-bigquerydatatransfer.iam.gserviceaccount.com"
    sapol = s.post(f"https://iam.googleapis.com/v1/projects/{p}/serviceAccounts/{sa}:getIamPolicy").json()
    tc = "roles/iam.serviceAccountTokenCreator"
    b = next((x for x in sapol.setdefault("bindings", []) if x["role"] == tc), None)
    if b is None or agent not in b["members"]:
        if b is None:
            sapol["bindings"].append({"role": tc, "members": [agent]})
        else:
            b["members"].append(agent)
        s.post(f"https://iam.googleapis.com/v1/projects/{p}/serviceAccounts/{sa}:setIamPolicy",
               json={"policy": sapol}).raise_for_status()
    print(f"{sa}: {tc} for the Data Transfer Service agent")
    grant_dataset(bigquery.Client(project=p, location=a.location), f"{p}.gift_ml", "WRITER", sa)
    grant_dataset(bigquery.Client(project=a.features_project, location=a.location), f"{a.features_project}.gift_gold", "READER", sa)

    query = (HERE.parent / "labs" / "ch14" / "score.sql").read_text(encoding="utf-8").replace("pw-ebook.", f"{a.features_project}.")
    base = f"https://bigquerydatatransfer.googleapis.com/v1/projects/{p}/locations/{a.location}/transferConfigs"
    configs = s.get(base, params={"dataSourceIds": "scheduled_query"}).json().get("transferConfigs", [])
    body = {"displayName": NAME, "dataSourceId": "scheduled_query", "schedule": SCHEDULE, "params": {"query": query}}
    existing = next((c for c in configs if c["displayName"] == NAME), None)
    if existing:
        r = s.patch(f"https://bigquerydatatransfer.googleapis.com/v1/{existing['name']}",
                    params={"updateMask": "params,schedule", "serviceAccountName": sa}, json=body)
    else:
        r = s.post(base, params={"serviceAccountName": sa}, json=body)
    if not r.ok:
        print(r.text[:500])
        return 1
    cfg = r.json()
    print(f"scheduled query '{NAME}': {SCHEDULE} UTC, runs as {cfg.get('ownerInfo', {}).get('email', sa)}")
    if not a.run_now:
        return 0
    now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    runs = s.post(f"https://bigquerydatatransfer.googleapis.com/v1/{cfg['name']}:startManualRuns",
                  json={"requestedRunTime": now}).json().get("runs", [])
    run = runs[0]["name"]
    for _ in range(60):
        st = s.get(f"https://bigquerydatatransfer.googleapis.com/v1/{run}").json()
        if st.get("state") in ("SUCCEEDED", "FAILED", "CANCELLED"):
            print("run", st["state"], st.get("errorStatus", {}).get("message", ""))
            return 0 if st["state"] == "SUCCEEDED" else 1
        time.sleep(10)
    print("run still going; check the console")
    return 0


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--prod-project", required=True)
    ap.add_argument("--features-project", required=True)
    ap.add_argument("--location", default="europe-west2")
    ap.add_argument("--run-now", action="store_true")
    sys.exit(main(ap.parse_args()))
