"""Builds the README's diagrams (docs/diagrams/*.drawio and *.png) in the book's "Ledger" style.

    SKETCH_DIR=<folder holding the series' sketch.py> python docs/diagrams/make_diagrams.py

Needs the draw.io desktop app (for the PNG export) and the Governed MLOps series' diagram builder, sketch.py. To change
a diagram by hand instead, open its .drawio file in draw.io.
"""
from __future__ import annotations

import os
import sys
from html import escape
from pathlib import Path

sys.path.insert(0, os.environ.get("SKETCH_DIR", "."))
from sketch import Diagram, PALETTES  # noqa: E402

P = PALETTES["bqml"]
OUT = Path(__file__).resolve().parent
PAGE = "#FFFDF8"     # paper behind everything, so the PNG reads on a dark page too
OFF = P["accent"]    # saffron: off by default


class D(Diagram):
    def __init__(self, name, w, h):
        super().__init__(name, P, sketch=False)
        # the page: an opaque background (GitHub's dark theme would otherwise show through)
        self._cell("", f"rounded=0;fillColor={PAGE};strokeColor=none;", -10, -10, w + 20, h + 20)

    def icon(self, *a, **k):
        i = super().icon(*a, **k)
        self.cap = getattr(self, "cap", {})
        self.cap[i] = f"c{self.n}"  # the caption cell just made under the icon
        return i

    def below(self, i):
        """The caption under an icon: vertical arrows start or end there, so they never cross the text."""
        return self.cap.get(i, i)

    def area(self, label, x, y, w, h, fill=None, dashed=False, stroke=None):
        st = (f"rounded=1;arcSize=3;html=1;whiteSpace=wrap;fillColor={fill or P['fill']};"
              f"strokeColor={stroke or P['main']};strokeWidth=2;verticalAlign=top;align=left;spacingLeft=12;"
              f"spacingTop=6;fontFamily={self.font};fontSize=16;fontColor={P['main']};" + ("dashed=1;" if dashed else ""))
        return self._cell(f"<b>{label}</b>", st, x, y, w, h)

    def card(self, icon, x, y, w, h, title, lines, off=False, size=44):
        """A box with an icon on the left and a title plus lines of text on the right."""
        stroke = OFF if off else P["main"]
        st = (f"rounded=1;arcSize=6;html=1;whiteSpace=wrap;fillColor=#FFFFFF;strokeColor={stroke};strokeWidth=2;"
              + ("dashed=1;" if off else ""))
        box = self._cell("", st, x, y, w, h)
        self.icon(icon, x + 12, y + 12, size=size)
        body = f"<b>{title}</b>" + "".join(f"<br>{ln}" for ln in lines)
        self._cell(body, f"text;html=1;whiteSpace=wrap;align=left;verticalAlign=top;strokeColor=none;"
                         f"fontFamily={self.font};fontSize=13;fontColor={P['ink']};spacingTop=0;",
                   x + size + 22, y + 8, w - size - 30, h - 12)
        return box

    def link(self, src, dst, label="", dashed=False, color=None, points=(), exit=None, entry=None, bg=PAGE):
        """An arrow with optional waypoints and fixed exit/entry points."""
        i = self._id()
        st = (f"html=1;endArrow=classic;strokeWidth=2;strokeColor={color or P['main']};fontFamily={self.font};"
              f"fontSize=13;fontColor={P['ink']};labelBackgroundColor={bg};rounded=1;"
              + ("dashed=1;" if dashed else ""))
        if points:
            st += "edgeStyle=none;"
        if exit:
            st += f"exitX={exit[0]};exitY={exit[1]};exitDx=0;exitDy=0;"
        if entry:
            st += f"entryX={entry[0]};entryY={entry[1]};entryDx=0;entryDy=0;"
        pts = ""
        if points:
            pts = '<Array as="points">' + "".join(f'<mxPoint x="{px}" y="{py}"/>' for px, py in points) + "</Array>"
        self.cells.append(f'<mxCell id="{i}" value="{escape(label)}" style="{escape(st)}" edge="1" parent="1" '
                          f'source="{src}" target="{dst}"><mxGeometry relative="1" as="geometry">{pts}'
                          f"</mxGeometry></mxCell>")
        return i


def architecture():
    d = D("architecture", 1100, 700)
    d.title("The lab across two projects", 0, 0, 1100)
    d.area("Test project (TEST)", 190, 50, 560, 640)
    d.area("Prod project (PROD)", 800, 50, 300, 640)
    lap = d.icon("laptop", 52, 130, "Your laptop", "generate, load, dbt, Terraform", label_w=150)
    gh = d.icon("web", 52, 350, "GitHub", "checks, deploy, promote", label_w=150)
    bronze = d.icon("bigquery", 250, 130, "gift_bronze", "as it arrived", label_w=150)
    silver = d.icon("bigquery", 430, 130, "gift_silver", "clean history", label_w=150)
    gold = d.icon("bigquery", 610, 130, "gift_gold", "weekly feature tables", label_w=150)
    wif = d.icon("cloud_iam", 250, 350, "Workload Identity", "no keys", label_w=150)
    dform = d.icon("cloud_scheduler", 430, 350, "Dataform", "runs as dataform-gift", label_w=150)
    ml = d.icon("cloud_machine_learning", 610, 350, "gift_ml (test)", "training, models, gates", label_w=150)
    reg = d.icon("cloud_machine_learning", 610, 560, "Model Registry", "gift_lapse_risk versions", label_w=150)
    sq = d.icon("cloud_scheduler", 920, 130, "Weekly scoring", "Mondays, as gift-scoring", label_w=160)
    prod = d.icon("bigquery", 920, 350, "gift_ml (prod)", "lapse_risk, approvals, list", label_w=170)
    team = d.icon("person", 920, 560, "Retention team", "the weekly at-risk list", label_w=160)
    d.link(lap, bronze, "load")
    d.link(bronze, silver, "")
    d.link(silver, gold, "")
    d.link(dform, d.below(silver), "builds silver, gold", bg=P["fill"])
    d.link(d.below(gold), ml, "training table", bg=P["fill"])
    d.link(d.below(ml), reg, "register", bg=P["fill"])
    d.link(gh, wif, "token")
    d.link(wif, dform, "deploy", bg=P["fill"])
    d.link(gold, sq, "reads features")
    d.link(ml, prod, "promote")
    d.link(d.below(sq), prod, "writes the list", bg=P["fill"])
    d.link(d.below(prod), team, "", bg=P["fill"])
    return d


def terraform_creates():
    d = D("terraform-creates", 1240, 790)
    d.title("What terraform apply creates", 0, 0, 1240)
    d.area("Test project", 0, 50, 800, 700)
    d.area("Prod project", 830, 50, 410, 700)
    W = 350
    d.card("api_analytics", 20, 100, W, 110, "APIs",
           ["BigQuery, Dataform, IAM, IAM Credentials,", "Security Token Service, Resource Manager,",
            "Vertex AI (for the Model Registry)"])
    d.card("bigquery", 20, 230, W, 110, "Datasets (europe-west2)",
           ["gift_bronze, gift_silver, gift_gold,", "gift_assertions, gift_ml,",
            "gift_dbt_silver, gift_dbt_gold, gift_dbt_tests"])
    d.card("cloud_scheduler", 20, 360, W, 90, "Dataform",
           ["repository gift-feature-tables", "release configuration production"])
    sch = d.card("cloud_scheduler", 20, 470, W, 110, "Schedules (off by default)",
                 ["silver-hourly at :15 every hour", "gold-weekly on Mondays at 04:00", "run as dataform-gift"],
                 off=True)
    gift = d.card("cloud_iam", 410, 100, W, 100, "dataform-gift (runs the SQL)",
                  ["BigQuery Job User on the project", "reads gift_bronze", "writes silver, gold, assertions"])
    agent = d.card("cloud_iam", 410, 270, W, 70, "Dataform service agent",
                   ["Token Creator on dataform-gift"])
    wif = d.card("identity_aware_proxy", 410, 400, W, 80, "Workload Identity pool",
                 ["github-ml-in-sql, provider github:", "accepts your repository only"])
    dep = d.card("cloud_iam", 410, 560, W, 100, "dataform-deploy (CI)",
                 ["Dataform Editor on the project", "Service Account User on dataform-gift",
                  "usable from environment production only"])
    d.card("api_analytics", 850, 100, W, 80, "APIs",
           ["BigQuery, Data Transfer Service,", "IAM, IAM Credentials, Resource Manager"])
    d.card("bigquery", 850, 200, W, 80, "Dataset gift_ml (prod)",
           ["the promoted model, approvals,", "the weekly at-risk list"])
    sc = d.card("cloud_iam", 850, 300, W, 100, "gift-scoring (runs the scoring)",
                ["BigQuery Job User on prod", "writes prod gift_ml", "reads gift_gold in test"])
    dts = d.card("cloud_iam", 850, 460, W, 70, "Data Transfer Service agent",
                 ["Token Creator on gift-scoring"])
    d.card("cloud_scheduler", 850, 560, W, 75, "Weekly scoring (off by default)",
           ["scheduled query, Mondays 06:00 UTC", "runs as gift-scoring"], off=True)
    d.card("cloud_iam", 850, 655, W, 75, "gift-promote (off by default)",
           ["for promote-model.yml"], off=True, size=40)
    d.link(agent, gift, "acts as", exit=(0.5, 0), entry=(0.5, 1), bg=P["fill"])
    d.link(wif, dep, "production only", exit=(0.5, 1), entry=(0.5, 0), bg=P["fill"])
    d.link(dep, gift, "", exit=(1, 0.5), entry=(1, 0.5), points=[(780, 610), (780, 150)])
    d.text("may act as", 650, 508, 120, 24, size=13, align="right")
    d.link(dts, sc, "acts as", exit=(0.5, 0), entry=(0.5, 1), bg=P["fill"])
    d.link(sch, gift, "", exit=(1, 0.5), entry=(0, 0.5), points=[(390, 525), (390, 150)])
    d.text("Solid: always created. Dashed saffron: a variable turns it on (enable_dataform_schedules, "
           "enable_weekly_scoring, enable_promote_ci).", 0, 760, 1240, 24, size=13)
    return d


def cicd():
    d = D("cicd-wif", 1160, 520)
    d.title("CI/CD with Workload Identity Federation: no keys", 0, 0, 1160)
    d.area("GitHub (your repository)", 0, 50, 1160, 190)
    d.area("Google Cloud (test project)", 0, 290, 1160, 200)
    dev = d.icon("person", 60, 110, "You", "a pull request", label_w=150)
    chk = d.icon("container_builder", 260, 110, "checks.yml", "compile, parse, lint", label_w=150)
    mrg = d.icon("web", 480, 110, "Merge to main", "after review", label_w=150)
    dpl = d.icon("container_builder", 700, 110, "deploy-dataform.yml", "environment production", label_w=170)
    tok = d.icon("key_management_service", 940, 110, "OIDC token", "repo, branch, environment", label_w=170)
    sts = d.icon("identity_aware_proxy", 940, 370, "Pool and provider", "accepts your repository only", label_w=180)
    sa = d.icon("cloud_iam", 700, 370, "dataform-deploy", "token for about an hour", label_w=170)
    df = d.icon("cloud_scheduler", 480, 370, "Dataform", "push, compile, schedules", label_w=160)
    gift = d.icon("cloud_iam", 260, 370, "dataform-gift", "runs the SQL", label_w=150)
    bq = d.icon("bigquery", 60, 370, "BigQuery", "silver and gold", label_w=150)
    d.link(dev, chk, "pull request")
    d.link(chk, mrg, "green")
    d.link(mrg, dpl, "push")
    d.link(dpl, tok, "asks GitHub")
    d.link(d.below(tok), sts, "exchange", bg=P["fill"])
    d.link(sts, sa, "production only", bg=P["fill"])
    d.link(sa, df, "deploy", bg=P["fill"])
    d.link(df, gift, "runs as", bg=P["fill"])
    d.link(gift, bq, "", bg=P["fill"])
    d.text("Nothing secret is stored in GitHub. checks.yml never touches Google Cloud, so it also runs on forks.",
           0, 495, 1160, 24, size=13)
    return d


def dataflow():
    d = D("data-flow", 1180, 500)
    d.title("From arrival to the weekly list", 0, 0, 1180)
    d.area("Data (test project, Dataform or dbt)", 0, 50, 1180, 210)
    d.area("Model (test, then prod)", 0, 290, 1180, 200)
    src = d.icon("cloud_sql", 70, 110, "Four sources", "CDC, Pub/Sub, Kafka, an API", label_w=190)
    bronze = d.icon("bigquery", 310, 110, "Bronze", "every change as it arrived", label_w=190)
    silver = d.icon("bigquery", 550, 110, "Silver", "duplicates gone, history kept", label_w=200)
    gold = d.icon("bigquery", 790, 110, "Gold", "features per customer, weekly", label_w=200)
    chk = d.icon("cloud_security_scanner", 1030, 110, "Checks", "assertions and tests", label_w=160)
    train = d.icon("bigquery", 70, 350, "Training table", "labels as of each Monday", label_w=180)
    model = d.icon("cloud_machine_learning", 280, 350, "Model", "boosted trees in SQL", label_w=160)
    gate = d.icon("cloud_security_scanner", 490, 350, "Gate", "minimum AUC, no worse", label_w=170)
    prom = d.icon("cloud_iam", 700, 350, "Promotion", "a named approver", label_w=150)
    score = d.icon("cloud_scheduler", 900, 350, "Weekly scoring", "this week's gold, in prod", label_w=170)
    lst = d.icon("person", 1090, 350, "The list", "call or email", label_w=110)
    d.link(src, bronze, "load", bg=P["fill"])
    d.link(bronze, silver, "hourly", bg=P["fill"])
    d.link(silver, gold, "weekly", bg=P["fill"])
    d.link(gold, chk, "", bg=P["fill"])
    d.link(d.below(gold), train, "point-in-time join", exit=(0.5, 1), entry=(0.5, 0),
           points=[(818, 275), (98, 275)], bg=PAGE)
    d.link(train, model, "train", bg=P["fill"])
    d.link(model, gate, "evaluate", bg=P["fill"])
    d.link(gate, prom, "passes", bg=P["fill"])
    d.link(prom, score, "copy to prod", bg=P["fill"])
    d.link(score, lst, "", bg=P["fill"])
    return d


if __name__ == "__main__":
    for make in (architecture, terraform_creates, cicd, dataflow):
        print(make().save(OUT))
