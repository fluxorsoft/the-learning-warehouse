"""Puts the Dataform project in this folder into a Dataform repository in your project, with its schedules.

    python deploy/deploy_dataform.py setup --project <project> [--location europe-west2]
    python deploy/deploy_dataform.py deploy --project <project>       # code and schedules only (what CI runs)
    python deploy/deploy_dataform.py deploy --project <project> --no-schedules   # code only, no schedules
    python deploy/deploy_dataform.py run --project <project>          # run every action now and wait
    python deploy/deploy_dataform.py run --project <project> --full-refresh   # after reloading bronze
    python deploy/deploy_dataform.py status --project <project>       # the repository, schedules and last runs

`setup` is safe to repeat. It creates:
  - a service account, dataform-gift, that the runs use: it can run BigQuery jobs, read gift_bronze and write
    gift_silver, gift_gold and gift_assertions (dataset grants, nothing project-wide beyond jobs)
  - the datasets gift_silver, gift_gold and gift_assertions
  - the Dataform repository gift-feature-tables, its code pushed from ../dataform (no Git remote needed)
  - a release configuration, production, holding the compiled code; setup compiles after every push (a
    repository without a Git remote cannot compile on a timer: connect one to Git to add a cron here)
  - two workflow configurations (the schedules): silver-hourly at :15 every hour (tag silver) and gold-weekly on
    Mondays at 04:00 (tag gold, after the week's snapshot)
`deploy` does only the last three: push the code, compile it, point the schedules at it. It is what GitHub Actions
runs (.github/workflows/deploy-dataform.yml) and needs only Dataform Editor and permission to act as dataform-gift.
`--no-schedules` (setup and deploy) leaves step 6 out: use it when the schedules are off, for example when Terraform
made the rest (terraform/, enable_dataform_schedules = false). Schedules that already exist are left as they are.
Uses your gcloud application-default credentials (in GitHub Actions: Workload Identity Federation). `setup` needs
permission to create service accounts, grant roles and use Dataform in the project.
"""

from __future__ import annotations

import argparse
import base64
import os
import re
import sys
import time
from pathlib import Path

import google.auth
from google.auth.transport.requests import AuthorizedSession
from google.cloud import bigquery

HERE = Path(__file__).resolve().parent
CODE = HERE.parent / "dataform"
REPO, SA_ID, TZ = "gift-feature-tables", "dataform-gift", "Europe/London"
WRITE = ["gift_silver", "gift_gold", "gift_assertions"]
READ = ["gift_bronze"]
SCHEDULES = {  # workflow configuration: (cron, tags, what it shows)
    "silver-hourly": ("15 * * * *", ["silver"], "bronze to silver every hour: new arrivals, duplicates removed"),
    "gold-weekly": ("0 4 * * 1", ["gold"], "the weekly feature snapshot, Mondays after midnight UTC"),
}
AUTHOR = {"name": "Feature tables tutorial", "emailAddress": "tutorial@example.com"}


class Api:
    def __init__(self, project: str, location: str, session=None):
        if session is None:
            creds, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/cloud-platform"])
            session = AuthorizedSession(creds)
        self.s, self.project, self.location = session, project, location
        self.base = f"https://dataform.googleapis.com/v1/projects/{project}/locations/{location}"
        self.repo = f"{self.base}/repositories/{REPO}"

    def call(self, method: str, url: str, ok=(200,), **kw):
        r = self.s.request(method, url, **kw)
        if r.status_code not in ok:
            raise SystemExit(f"{method} {url.split('googleapis.com/')[-1]}: {r.status_code} {r.text[:400]}")
        return r.json() if r.text else {}

    def exists(self, url: str) -> bool:
        return self.s.get(url).status_code == 200


def sa_email(project: str) -> str:
    return f"{SA_ID}@{project}.iam.gserviceaccount.com"


def add_binding(api: Api, get_url: str, set_url: str, role: str, member: str, post_get=True):
    policy = api.call("POST" if post_get else "GET", get_url, json={} if post_get else None)
    for b in policy.setdefault("bindings", []):
        if b["role"] == role:
            if member in b["members"]:
                return
            b["members"].append(member)
            break
    else:
        policy["bindings"].append({"role": role, "members": [member]})
    api.call("POST", set_url, json={"policy": policy})


def setup(api: Api, bq: bigquery.Client, schedules: bool = True) -> None:
    p, sa = api.project, sa_email(api.project)
    # 1. the identity the runs use
    iam = f"https://iam.googleapis.com/v1/projects/{p}/serviceAccounts"
    if not api.exists(f"{iam}/{sa}"):
        api.call("POST", iam, json={"accountId": SA_ID, "serviceAccount": {
            "displayName": "Dataform runs of the feature-tables tutorial"}})
        time.sleep(10)
    print("service account", sa)
    crm = f"https://cloudresourcemanager.googleapis.com/v1/projects/{p}"
    add_binding(api, f"{crm}:getIamPolicy", f"{crm}:setIamPolicy", "roles/bigquery.jobUser", f"serviceAccount:{sa}")
    # 2. datasets and dataset grants
    for name in WRITE + READ:
        ds = bigquery.Dataset(f"{p}.{name}")
        ds.location = api.location
        ds = bq.create_dataset(ds, exists_ok=True)
        role = "WRITER" if name in WRITE else "READER"
        if not any(e.entity_id == sa and e.role == role for e in ds.access_entries):
            ds.access_entries = list(ds.access_entries) + [bigquery.AccessEntry(role, "userByEmail", sa)]
            bq.update_dataset(ds, ["access_entries"])
        print(f"dataset {name}: {role.lower()} for the service account")
    # 3. the repository, Dataform's service agent (made on request), and the agent allowed to act as the account
    if not api.exists(api.repo):
        api.call("POST", f"{api.base}/repositories?repositoryId={REPO}", json={})
    api.call("POST", f"https://serviceusage.googleapis.com/v1beta1/projects/{p}/services/dataform.googleapis.com"
                     ":generateServiceIdentity", json={})
    number = api.call("GET", f"https://cloudresourcemanager.googleapis.com/v1/projects/{p}")["projectNumber"]
    agent = f"serviceAccount:service-{number}@gcp-sa-dataform.iam.gserviceaccount.com"
    for attempt in range(6):                          # a new service agent takes a moment to be known to IAM
        try:
            add_binding(api, f"{iam}/{sa}:getIamPolicy", f"{iam}/{sa}:setIamPolicy",
                        "roles/iam.serviceAccountTokenCreator", agent)
            break
        except SystemExit:
            if attempt == 5:
                raise
            time.sleep(15)
    api.call("PATCH", f"{api.repo}?updateMask=serviceAccount", json={"serviceAccount": sa})
    print("repository", REPO, "runs as", sa)
    print("note: a new grant can take a few minutes to reach IAM. If the first run says the Dataform service agent "
          "cannot generate tokens, wait two or three minutes and run again.")
    deploy_code(api, schedules)


def deploy_code(api: Api, schedules: bool = True) -> None:
    """Steps 4 to 6 of setup, and all that CI needs: push the code, compile it, point the schedules at it. Needs only
    Dataform Editor and permission to act as the runs' service account (no IAM or dataset rights)."""
    p, sa = api.project, sa_email(api.project)
    # 4. the code: a workspace, every file, a commit, a push to the repository's own main branch
    ws = f"{api.repo}/workspaces/deploy"
    if not api.exists(ws):
        api.call("POST", f"{api.repo}/workspaces?workspaceId=deploy", json={})
    api.call("POST", f"{ws}:pull", ok=(200, 400, 409), json={"author": AUTHOR})
    files = sorted(f for f in CODE.rglob("*") if f.is_file())
    for f in files:
        path, data = f.relative_to(CODE).as_posix(), f.read_bytes()
        if path == "workflow_settings.yaml":         # the repository's copy names your project, not the placeholder
            data = re.sub(rb"(?m)^defaultProject:.*$", f"defaultProject: {p}".encode(), data)
        api.call("POST", f"{ws}:writeFile", json={"path": path, "contents": base64.b64encode(data).decode()})
    status = api.call("GET", f"{ws}:fetchFileGitStatuses").get("uncommittedFileChanges", [])
    if status:
        sha = os.environ.get("GITHUB_SHA", "")[:7]          # in GitHub Actions: the Git commit being deployed
        message = f"Deploy {sha} from GitHub Actions" if sha else "Feature tables tutorial"
        api.call("POST", f"{ws}:commit", json={"author": AUTHOR, "commitMessage": message})
        api.call("POST", f"{ws}:push", json={})
    print(f"code: {len(files)} files, {len(status)} changed")
    # 5. release configuration and its compiled code (Dataform refuses a compile schedule in a repository without a
    #    Git remote, so the compilation happens here, after each push, and the schedules run what it holds)
    rc = f"{api.repo}/releaseConfigs/production"
    body = {"gitCommitish": "main", "codeCompilationConfig": {}}
    if not api.exists(rc):
        api.call("POST", f"{api.repo}/releaseConfigs?releaseConfigId=production", json=body)
    compiled = compile_now(api)
    api.call("PATCH", f"{rc}?updateMask=releaseCompilationResult", json={**body, "releaseCompilationResult": compiled})
    print("release configuration production:", compiled.rsplit("/", 1)[-1])
    # 6. the schedules
    if not schedules:
        print("schedules: left out (--no-schedules)")
        return
    for name, (cron, tags, what) in SCHEDULES.items():
        wc = f"{api.repo}/workflowConfigs/{name}"
        body = {"releaseConfig": rc.split("dataform.googleapis.com/v1/")[1], "cronSchedule": cron, "timeZone": TZ,
                "invocationConfig": {"includedTags": tags, "transitiveDependenciesIncluded": False,
                                     "serviceAccount": sa}}
        current = api.call("GET", wc) if api.exists(wc) else None
        if current and not same_invocation(current.get("invocationConfig", {}), body["invocationConfig"]):
            api.call("DELETE", wc)                    # what a schedule runs cannot be changed: replace it
            current = None
        if current:
            api.call("PATCH", f"{wc}?updateMask=releaseConfig,cronSchedule,timeZone", json=body)
        else:
            api.call("POST", f"{api.repo}/workflowConfigs?workflowConfigId={name}", json=body)
        print(f"schedule {name}: {cron} ({TZ}), tags {tags}: {what}")


def same_invocation(stored: dict, wanted: dict) -> bool:
    """Whether a schedule already runs what we want. The API leaves out fields at their default (false) and adds
    fields of its own, so compare only the fields we set; replacing a schedule that has not changed would reset it
    and can make it miss its next run."""
    return all(stored.get(k, False if isinstance(v, bool) else None) == v for k, v in wanted.items())


def compile_now(api: Api) -> str:
    rc = f"{api.repo}/releaseConfigs/production".split("dataform.googleapis.com/v1/")[1]
    result = api.call("POST", f"{api.repo}/compilationResults", json={"releaseConfig": rc})
    errors = result.get("compilationErrors") or []
    if errors:
        raise SystemExit("compilation failed: " + "; ".join(e.get("message", "") for e in errors)[:800])
    return result["name"]


def run(api: Api, full_refresh: bool = False) -> int:
    compiled = compile_now(api)
    inv = api.call("POST", f"{api.repo}/workflowInvocations", json={
        "compilationResult": compiled, "invocationConfig": {"serviceAccount": sa_email(api.project),
                                                            "fullyRefreshIncrementalTablesEnabled": full_refresh}})
    name = inv["name"]
    print("invocation", name.rsplit("/", 1)[-1])
    while True:
        state = api.call("GET", f"https://dataform.googleapis.com/v1/{name}")["state"]
        if state not in ("RUNNING", "CANCELING"):
            break
        time.sleep(15)
    actions = api.call("GET", f"https://dataform.googleapis.com/v1/{name}:query?pageSize=200").get(
        "workflowInvocationActions", [])
    failed = 0
    for a in actions:
        t = a["target"]
        line = f"  {a['state']:<10} {t.get('schema')}.{t.get('name')}"
        if a["state"] == "FAILED":
            failed += 1
            line += "  " + (a.get("failureReason") or "")[:300]
        print(line)
    print("invocation", state, f"({len(actions)} actions, {failed} failed)")
    return 0 if state == "SUCCEEDED" else 1


def status(api: Api) -> None:
    for kind in ("releaseConfigs", "workflowConfigs"):
        for c in api.call("GET", f"{api.repo}/{kind}").get(kind, []):
            print(kind[:-1], c["name"].rsplit("/", 1)[-1], c.get("cronSchedule"), c.get("timeZone"),
                  (c.get("invocationConfig") or {}).get("includedTags", ""))
    runs = api.call("GET", f"{api.repo}/workflowInvocations?pageSize=100").get("workflowInvocations", [])
    runs.sort(key=lambda r: (r.get("invocationTiming") or {}).get("startTime", ""), reverse=True)
    for r in runs[:5]:
        print("run", r["name"].rsplit("/", 1)[-1], r["state"], (r.get("invocationTiming") or {}).get("startTime"))


def main(argv=None, session=None, credentials=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("command", choices=["setup", "deploy", "run", "status"])
    ap.add_argument("--project", required=True)
    ap.add_argument("--location", default="europe-west2")
    ap.add_argument("--full-refresh", action="store_true", help="run: rebuild incremental tables from scratch")
    ap.add_argument("--no-schedules", action="store_true", help="setup, deploy: do not create or update the schedules")
    a = ap.parse_args(argv)
    api = Api(a.project, a.location, session)
    if a.command == "setup":
        setup(api, bigquery.Client(project=a.project, location=a.location, credentials=credentials),
              not a.no_schedules)
    elif a.command == "deploy":
        deploy_code(api, not a.no_schedules)
    elif a.command == "run":
        return run(api, a.full_refresh)
    else:
        status(api)
    return 0


if __name__ == "__main__":
    sys.exit(main())
