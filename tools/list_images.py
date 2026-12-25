#!/usr/bin/env python
"""
List the container images of a sample and the keys that set them.

  python tools/list_images.py project/10.2/case1-postgres              print the table
  python tools/list_images.py project/10.2/case1-postgres --write      write it to IMAGES.md in the sample
  python tools/list_images.py project/10.2/case1-postgres -e customer.env   include the values you changed
  python tools/list_images.py project/10.2/case1-postgres --plain      one image per line, without the registry

Renders the releases that are enabled in common.yaml, or that a key can enable, with the values of common.env.
Nothing is deployed.
"""
from __future__ import annotations

import argparse
import concurrent.futures as futures
import re
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

import yaml

PAGES = "https://velotic-field.github.io/thingworx-charts/"
REGISTRY_VARS = ("IMAGE_REGISTRY", "THINGWORX_IMAGE_REGISTRY")
REGISTRY = "registry.example.com"
VAR = re.compile(r"\$\$|\$\{([A-Za-z_]\w*)\}|\$([A-Za-z_]\w*)")


def read_env(path: Path) -> dict[str, str]:
    """common.env accepts KEY=value and KEY: value, like Helmsman."""
    env = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        m = re.match(r"\s*([A-Za-z_]\w*)\s*[:=]\s*(.*?)\s*$", line)
        if m:
            v = m[2]
            env[m[1]] = v[1:-1] if len(v) > 1 and v[0] == v[-1] and v[0] in "'\"" else re.sub(r"\s+#.*$", "", v)
    return env


def substitute(text: str, env: dict[str, str]) -> str:
    # An unset name becomes a visible text. Only names that do not reach an image can be unset here.
    return VAR.sub(lambda m: "$" if m[0] == "$$" else env.get(m[1] or m[2], f"unset-{(m[1] or m[2]).lower()}"), text)


def leaves(node, source: str, path: str = "") -> dict:
    """Turn the values into nested dicts whose leaves are (value, source, path)."""
    if isinstance(node, dict):
        return {k: leaves(v, source, f"{path}.{k}" if path else str(k)) for k, v in node.items()}
    if isinstance(node, list):
        return {i: leaves(v, source, f"{path}[{i}]") for i, v in enumerate(node)}
    return (node, source, path)


def merge(base, over):
    if not (isinstance(base, dict) and isinstance(over, dict)):
        return over
    return {**base, **{k: merge(base[k], v) if k in base else v for k, v in over.items()}}


def chart_values(tgz: Path) -> dict:
    """Default values of the chart, with those of its subcharts under the name of the subchart."""
    result: dict = {}
    with tarfile.open(tgz) as tar:
        files = sorted((m for m in tar.getmembers() if re.fullmatch(r"[^/]+(/charts/[^/]+)*/values\.yaml", m.name)),
                       key=lambda m: -m.name.count("/"))
        for m in files:
            values = yaml.safe_load(tar.extractfile(m).read()) or {}
            subs = m.name.split("/charts/")[1:]
            tree = leaves(values, "chart default")
            for name in reversed([s.split("/")[0] for s in subs]):
                tree = {name: tree}
            result = merge(result, tree)
    return result


def candidates(tree, env):
    """All (image, keys) pairs that the values describe."""
    if not isinstance(tree, dict):
        text = tree[0]
        if isinstance(text, str) and re.fullmatch(r"\S+/\S+:\S+", text) and "://" not in text:
            yield substitute(text, env), [tree]
        return
    repo = tree.get("repository", tree.get("name"))
    if isinstance(repo, tuple) and isinstance(repo[0], str):
        parts = [tree.get("registry"), repo, tree.get("tag")]
        parts = [p for p in parts if isinstance(p, tuple) and p[0] not in (None, "")]
        text = {id(p): substitute(str(p[0]), env) for p in parts}
        if parts and parts[-1] is tree.get("tag"):
            yield "/".join(text[id(p)] for p in parts[:-1]) + ":" + text[id(parts[-1])], parts
    for v in tree.values():
        yield from candidates(v, env)


def norm(image: str) -> str:
    image = re.sub(r"^(docker\.io/)", "", image.split("@")[0])
    return re.sub(r"^library/", "", image)


def rendered_images(node, out: set[str]) -> None:
    if isinstance(node, dict):
        if isinstance(node.get("image"), str):
            out.add(node["image"])
        for v in node.values():
            rendered_images(v, out)
    elif isinstance(node, list):
        for v in node:
            rendered_images(v, out)


def describe(parts) -> str:
    result = []
    for value, source, path in parts:
        names = [a or b for a, b in (m.groups() for m in VAR.finditer(str(value))) if a or b]
        if names:
            result += [f"`{n}`" for n in names if n not in REGISTRY_VARS]
        elif not path.endswith("registry") or source == "chart default":
            result.append(f"`{path}`" + (" (chart default)" if source == "chart default" else f" in `{source}`"))
    return ", ".join(dict.fromkeys(result))


def collect(sample: Path, files: list[str]) -> dict[str, dict[str, set[str]]]:
    env = read_env(sample / "common.env")
    for f in files:
        env.update(read_env(sample / f))
    env.update({"DEPLOYMENT_CONTEXT": "context", "DEPLOYMENT_NAMESPACE": "namespace"})
    env.update({v: REGISTRY for v in REGISTRY_VARS})
    env.setdefault("DEPLOYMENT_NAME", "sn")
    template = sample / "customer.env.template"
    if template.exists():
        for name in re.findall(r"^#(\w+)=", template.read_text(encoding="utf-8"), re.M):
            env.setdefault(name, "example")
    raw = yaml.safe_load((sample / "common.yaml").read_text(encoding="utf-8"))
    state = yaml.safe_load(substitute((sample / "common.yaml").read_text(encoding="utf-8"), env))
    repos = {k: v for k, v in (state.get("helmRepos") or {}).items() if v}
    apps, optional = {}, {}
    for (_, original), (name, app) in zip(raw["apps"].items(), state["apps"].items()):
        switch = VAR.fullmatch(str(original.get("enabled")))
        off = str(app.get("enabled")).lower() != "true"
        if off and not switch:
            continue
        if off:
            optional[name] = switch[1] or switch[2]
        repo, _, chart = app["chart"].rpartition("/")
        apps[name] = (repos.get(repo, PAGES), chart, str(app["version"]),
                      app["namespace"], app["valuesFiles"])

    found: dict[str, dict[str, set[str]]] = {}
    with tempfile.TemporaryDirectory() as tmp:
        for repo, chart, version in sorted({a[:3] for a in apps.values()}):
            subprocess.run(["helm", "pull", chart, "--repo", repo, "--version", version, "-d", tmp], check=True)

        def one(item):
            name, (_, chart, version, namespace, files) = item
            tgz = Path(tmp) / f"{chart}-{version}.tgz"
            tree, args = chart_values(tgz), []
            for i, f in enumerate(files):
                text = (sample / f).read_text(encoding="utf-8")
                target = Path(tmp) / f"{name}-{i}.yaml"
                target.write_text(substitute(text, env), encoding="utf-8")
                args += ["-f", str(target)]
                tree = merge(tree, leaves(yaml.safe_load(text) or {}, f))
            r = subprocess.run(["helm", "template", name, str(tgz), "-n", namespace, *args],
                               capture_output=True, text=True, encoding="utf-8")
            if r.returncode:
                raise SystemExit(f"{name}: helm template failed: {r.stderr.strip()[:600]}")
            images: set[str] = set()
            for doc in yaml.safe_load_all(r.stdout):
                rendered_images(doc, images)
            keys = {}
            for image, parts in candidates(tree, env):
                keys.setdefault(norm(image), describe(parts))
            return name, {i: keys.get(norm(i), "not found, check the chart") for i in images}

        with futures.ThreadPoolExecutor(6) as pool:
            for name, images in pool.map(one, apps.items()):
                for image, key in images.items():
                    entry = found.setdefault(image, {"keys": set(), "apps": set()})
                    entry["keys"].add(key)
                    entry["apps"].add(f"{name} (only with `{optional[name]}=true`)" if name in optional else name)
    return found


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sample", type=Path)
    parser.add_argument("-e", "--env", action="append", default=[], help="env file in the sample, read after common.env")
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--plain", action="store_true")
    args = parser.parse_args()
    if args.write and args.env:
        parser.error("IMAGES.md describes the defaults: use --write without -e")
    found = collect(args.sample, args.env)
    outside = sorted(i for i in found if not i.startswith(REGISTRY + "/"))
    names = sorted(found, key=lambda i: i.removeprefix(REGISTRY + "/"))
    if args.plain:
        print("\n".join(i.removeprefix(REGISTRY + "/") for i in names))
    else:
        env = read_env(args.sample / "common.env")
        registry = next((v for v in REGISTRY_VARS if v in env), REGISTRY_VARS[0])
        text = [f"# Container images", "",
                f"All images come from the registry in `{registry}`. Push them there with the names and tags below, "
                f"or change the keys.", "",
                "| Image | Set by | Used by |", "|-------|--------|---------|"]
        for i in names:
            text.append(f"| `{i.removeprefix(REGISTRY + '/')}` | {'<br>'.join(sorted(found[i]['keys']))} | "
                        f"{', '.join(sorted(found[i]['apps']))} |")
        text += ["", "Generated by `python tools/list_images.py <sample> --write` from the releases that are "
                     "enabled in `common.yaml` or that a key can enable, with the default values. If your own env file changes an image, run the "
                     "command with `-e <file>` instead of `--write` to see your list.", ""]
        if args.write:
            (args.sample / "IMAGES.md").write_text("\n".join(text), encoding="utf-8", newline="\n")
            print(f"{args.sample}: {len(found)} images")
        else:
            print("\n".join(text))
    for i in outside:
        print(f"outside the registry: {i}", file=sys.stderr)
    return int(bool(outside))


if __name__ == "__main__":
    sys.exit(main())
