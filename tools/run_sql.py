"""Runs SQL in BigQuery and prints the result as a table: the labs' SQL files, or a query on the command line.

    python tools/run_sql.py labs/ch01/facts.sql --project <project>
    python tools/run_sql.py --project <project> -q "SELECT 1"

Every lab file is also meant to be pasted into the BigQuery console; this script is for running them all from a
terminal. A file may hold several statements separated by semicolons; each one's result is printed. `${project}` in a
file is replaced with --project. Uses your gcloud application-default credentials.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

from google.cloud import bigquery


def statements(sql: str):
    """Split on semicolons outside quotes and comments."""
    out, cur, quote, i = [], [], None, 0
    while i < len(sql):
        ch = sql[i]
        if quote:
            cur.append(ch)
            if ch == "\\" and i + 1 < len(sql):
                cur.append(sql[i + 1])
                i += 1
            elif ch == quote:
                quote = None
        elif sql.startswith("--", i):
            j = sql.find(chr(10), i)
            i = len(sql) if j < 0 else j
            continue
        elif ch in "'\"`":
            quote = ch
            cur.append(ch)
        elif ch == ";":
            out.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
        i += 1
    out.append("".join(cur))
    return [s.strip() for s in out if s.strip()]


def show(rows, schema, limit=40):
    cols = [f.name for f in schema]
    data = [["" if v is None else (f"{v:,}" if isinstance(v, int) and not isinstance(v, bool) else
                                   f"{v:,.4f}".rstrip("0").rstrip(".") if isinstance(v, float) else str(v))
             for v in r.values()] for r in rows[:limit]]
    widths = [max(len(c), *(len(d[i]) for d in data)) if data else len(c) for i, c in enumerate(cols)]
    print("  ".join(c.ljust(w) for c, w in zip(cols, widths, strict=False)))
    for d in data:
        print("  ".join(v.rjust(w) if v.replace(",", "").replace(".", "").lstrip("-").isdigit() else v.ljust(w)
                        for v, w in zip(d, widths, strict=False)))
    if len(rows) > limit:
        print(f"... {len(rows) - limit} more rows")


def run_script(client, sql):
    """A BigQuery script (DECLARE, ASSERT...) must run as one job. Print each SELECT's result, then the outcome."""
    job = client.query(sql)
    try:
        job.result()
        failed = None
    except Exception as e:  # an ASSERT that fails ends the script with its message
        failed = getattr(e, "message", str(e))
    for child in sorted(client.list_jobs(parent_job=job.job_id), key=lambda j: j.created):
        if child.statement_type == "SELECT" and child.state == "DONE" and not child.error_result                 and not child.query.lstrip().upper().startswith("DECLARE"):
            r = child.result()
            show(list(r), r.schema)
            print()
    if failed:
        m = re.search(r"Query error: (.*?)( at \[\d+:\d+\])", failed)
        print("SCRIPT STOPPED:", m.group(1) if m else failed.splitlines()[0])
        return 1
    print("SCRIPT: every statement passed")
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("file", nargs="?")
    ap.add_argument("-q", "--query")
    ap.add_argument("--project", required=True)
    ap.add_argument("--location", default="europe-west2")
    a = ap.parse_args()
    sql = a.query if a.query else Path(a.file).read_text(encoding="utf-8")
    sql = sql.replace("${project}", a.project)
    client = bigquery.Client(project=a.project, location=a.location)
    if re.search(r"(?im)^\s*(DECLARE|ASSERT|BEGIN)\b", sql):
        return run_script(client, sql)
    for stmt in statements(sql):
        job = client.query(stmt)
        rows = list(job.result())
        if job.statement_type == "SELECT" or rows:
            show(rows, job.result().schema if rows else [])
        else:
            print(f"{job.statement_type}: done" + (f", {job.num_dml_affected_rows:,} rows" if job.num_dml_affected_rows else ""))
        print()


if __name__ == "__main__":
    sys.exit(main())
