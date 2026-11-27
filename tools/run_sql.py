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
    sql = re.sub(r"(?m)^\s*--.*$", "", sql)
    return [s.strip() for s in sql.split(";") if s.strip()]


def show(rows, schema, limit=40):
    cols = [f.name for f in schema]
    data = [["" if v is None else (f"{v:,}" if isinstance(v, int) and not isinstance(v, bool) else
                                   f"{v:,.4f}".rstrip("0").rstrip(".") if isinstance(v, float) else str(v))
             for v in r.values()] for r in rows[:limit]]
    widths = [max(len(c), *(len(d[i]) for d in data)) if data else len(c) for i, c in enumerate(cols)]
    print("  ".join(c.ljust(w) for c, w in zip(cols, widths)))
    for d in data:
        print("  ".join(v.rjust(w) if v.replace(",", "").replace(".", "").lstrip("-").isdigit() else v.ljust(w)
                        for v, w in zip(d, widths)))
    if len(rows) > limit:
        print(f"... {len(rows) - limit} more rows")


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
