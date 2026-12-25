#!/usr/bin/env python
"""
Render a generated sample the way Helmsman does and check the resulting manifests.

  python tools/check_sample.py project/10.2/case1-postgres                      synthetic values, offline cluster
  python tools/check_sample.py project/10.2/case1-postgres -e customer.env      your values
  python tools/check_sample.py project/10.2/case1-postgres -e customer.env --context <ctx>
                                                                          plus a server-side dry-run

The server-side dry-run finds misspelled fields that Helm 4 rejects at install time.
Rendered manifests can contain passwords, so they go to a temporary folder that is deleted.
"""
from __future__ import annotations

import argparse
import concurrent.futures as futures
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import yaml
from dotenv import dotenv_values

FORBIDDEN = re.compile(r"(?!)")   # text that must not appear in the manifests; empty here

SYNTHETIC = [
    {"DEPLOYMENT_CONTEXT": "ctx-a", "DEPLOYMENT_NAMESPACE": "team-a", "CLUSTER_NAME": "aks-a",
     "CLUSTER_DOMAIN": "example.com", "IMAGE_REGISTRY": "registry-a.example.com", "DEPLOYMENT_NAME": "sn"},
    {"DEPLOYMENT_CONTEXT": "ctx-b", "DEPLOYMENT_NAMESPACE": "team-b", "CLUSTER_NAME": "aks-b",
     "CLUSTER_DOMAIN": "example.org", "IMAGE_REGISTRY": "registry-b.example.org/mirror", "DEPLOYMENT_NAME": "prod"},
]


def substitute(text: str, env: dict[str, str], source: str) -> str:
    def value(m: re.Match) -> str:
        if m[0] == "$$":
            return "$"
        name = m[1] or m[2]
        if name not in env:
            raise SystemExit(f"Error: {name} has no value (used in {source})")
        return env[name]
    return re.sub(r"\$\$|\$\{([A-Za-z_]\w*)\}|\$([A-Za-z_]\w*)", value, text)


def images(node) -> set[str]:
    if isinstance(node, dict):
        found = {node["image"]} if isinstance(node.get("image"), str) else set()
        return found.union(*(images(v) for v in node.values()))
    if isinstance(node, list):
        return set().union(*(images(v) for v in node))
    return set()


def check(sample: Path, env: dict[str, str], context: str | None, own_values: bool) -> tuple[list[str], set[str]]:
    state = yaml.safe_load(substitute((sample / "common.yaml").read_text(encoding="utf-8"), env, "common.yaml"))
    repo = state["helmRepos"]["thingworx-charts"]
    problems: list[str] = []
    found: set[str] = set()

    with tempfile.TemporaryDirectory() as tmp:
        # Pull every chart once; parallel pulls of the same chart collide in the Helm cache.
        for name, version in sorted({(a["chart"].split("/", 1)[1], a["version"]) for a in state["apps"].values()}):
            subprocess.run(["helm", "pull", name, "--repo", repo, "--version", version, "-d", tmp], check=True)

        def one(item) -> tuple[list[str], set[str]]:
            name, app = item
            files = []
            for i, f in enumerate(app["valuesFiles"]):
                target = Path(tmp) / f"{name}-{i}.yaml"
                target.write_text(substitute((sample / f).read_text(encoding="utf-8"), env, f), encoding="utf-8")
                files += ["-f", str(target)]
            chart = Path(tmp) / f"{app['chart'].split('/', 1)[1]}-{app['version']}.tgz"
            r = subprocess.run(["helm", "template", name, str(chart), "-n", app["namespace"], *files],
                               capture_output=True, text=True, encoding="utf-8")
            if r.returncode:
                return [f"{name}: helm template failed: {r.stderr.strip()[:400]}"], set()
            docs = [d for d in yaml.safe_load_all(r.stdout) if d]
            bad = [] if own_values else [
                f"{name}: line {n}: {m[0]}" for n, line in enumerate(r.stdout.splitlines(), 1)
                if (m := FORBIDDEN.search(line))]
            if context and docs:
                k = subprocess.run(["kubectl", "--context", context, "-n", app["namespace"], "apply", "--server-side",
                                    "--dry-run=server", "--force-conflicts", "--field-manager=helm", "-f", "-"],
                                   input=r.stdout, capture_output=True, text=True, encoding="utf-8")
                if k.returncode:
                    bad += [f"{name}: {l[:300]}" for l in k.stderr.splitlines() if l.strip()]
            return bad, images(docs)

        with futures.ThreadPoolExecutor(6) as pool:
            for bad, img in pool.map(one, state["apps"].items()):
                problems += bad
                found |= img

    foreign = sorted(i for i in found if not i.startswith(env["IMAGE_REGISTRY"] + "/"))
    problems += [f"image outside IMAGE_REGISTRY: {i}" for i in foreign]
    print(f"namespace {env['DEPLOYMENT_NAMESPACE']}: {len(state['apps'])} apps, {len(found)} images, {len(problems)} problems")
    return problems, found


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sample", type=Path)
    parser.add_argument("-e", dest="envfiles", action="append", type=Path, default=[])
    parser.add_argument("--context", help="kubectl context for a server-side dry-run")
    parser.add_argument("--images", action="store_true", help="list the images")
    args = parser.parse_args()

    base = dict(dotenv_values(args.sample / "common.env", interpolate=False))
    if args.envfiles:
        env = dict(base)
        for f in args.envfiles:
            env.update(dotenv_values(f, interpolate=False))
        runs = [env]
    else:
        template = (args.sample / "customer.env.template").read_text(encoding="utf-8")
        required = re.findall(r"^#(\w+)=", template, re.M)
        runs = [{**base, **{k: f"synthetic-{k.lower().replace('_', '-')}" for k in required}, **s} for s in SYNTHETIC]

    failed = False
    for env in runs:
        problems, found = check(args.sample, env, args.context, bool(args.envfiles))
        failed |= bool(problems)
        print("\n".join("  " + p for p in problems), end="\n" if problems else "")
        if args.images:
            print("\n".join("  " + i for i in sorted(found)))
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
