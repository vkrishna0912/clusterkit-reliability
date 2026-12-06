#!/usr/bin/env python3
"""Render the hub app-of-apps the way Argo CD would, without a cluster.

1. `helm template` the root chart (gitops/apps/hub) -> Applications + extras.
2. For every Application: `helm template` its upstream chart with the same
   valueFiles ($values/... resolved to this repo) and inline valuesObject.
3. Write everything to an output directory for kubeconform.

Catches broken templates, chart value-schema errors (Loki ships a strict
schema) and version typos before Argo CD ever sees them.

    python3 scripts/ci/render_apps.py [--out rendered] [--kube-version 1.34]
"""

from __future__ import annotations

import argparse
import subprocess
import sys
import tempfile
from pathlib import Path

import yaml

REPO = Path(__file__).resolve().parents[2]
ROOT_CHART = REPO / "gitops/apps/hub"
# Let charts render resources they gate on CRDs being present.
API_VERSIONS = ["monitoring.coreos.com/v1", "cert-manager.io/v1"]


def helm(*args: str) -> str:
    proc = subprocess.run(["helm", *args], capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        sys.stderr.write(proc.stderr)
        raise SystemExit(f"helm {' '.join(args[:3])} ... failed")
    return proc.stdout


def render_app(app: dict, out: Path, kube_version: str) -> None:
    name = app["metadata"]["name"]
    spec = app["spec"]
    sources = spec.get("sources") or [spec["source"]]
    chart_src = next(s for s in sources if "chart" in s)
    helm_cfg = chart_src.get("helm", {})

    with tempfile.TemporaryDirectory() as tmp:
        args = [
            "template",
            helm_cfg.get("releaseName", name),
            chart_src["chart"],
            "--repo", chart_src["repoURL"],
            "--version", str(chart_src["targetRevision"]),
            "--namespace", spec["destination"]["namespace"],
            "--kube-version", kube_version,
            "--include-crds",
        ]
        for api in API_VERSIONS:
            args += ["--api-versions", api]
        for vf in helm_cfg.get("valueFiles", []):
            path = REPO / vf.removeprefix("$values/")
            if not path.is_file():
                raise SystemExit(f"{name}: value file {vf} not found")
            args += ["-f", str(path)]
        if helm_cfg.get("valuesObject"):
            inline = Path(tmp) / "inline.yaml"
            inline.write_text(yaml.safe_dump(helm_cfg["valuesObject"]))
            args += ["-f", str(inline)]

        print(f"  {name}: {chart_src['chart']}@{chart_src['targetRevision']}")
        (out / f"{name}.yaml").write_text(helm(*args))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="rendered")
    ap.add_argument("--kube-version", default="1.34")
    a = ap.parse_args()

    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)

    root = helm("template", "hub-root", str(ROOT_CHART), "--namespace", "argocd")
    (out / "_root.yaml").write_text(root)

    apps = [d for d in yaml.safe_load_all(root) if d and d.get("kind") == "Application"]
    print(f"root chart: {len(apps)} Applications")
    for app in apps:
        render_app(app, out, a.kube_version)


if __name__ == "__main__":
    main()
