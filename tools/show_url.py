#!/usr/bin/env python
"""
Show the ThingWorx URL of a sample, from the ingress host and the values in its env files.

  python tools/show_url.py project/10.2/case1-postgres -e customer.env    URL of your deployment
  python tools/show_url.py project/9.7/test0                             URL with the values of common.env
  python tools/show_url.py project/9.7/test0 --write                     write it to README.md in the sample
  python tools/show_url.py project/[0-9]*/*/ --check                     fail if a README.md is out of date

Needs Python only. Nothing is deployed.
"""
from __future__ import annotations

import argparse
import glob
import re
import sys
from pathlib import Path

VALUES = ("deployment/thingworx.yaml", "thingworx/main.yaml")
VAR = re.compile(r"\$\{?([A-Za-z_]\w*)\}?")
START, END = "<!-- URL-START: written by tools/show_url.py -->", "<!-- URL-END -->"
# For keys that have no default. The same examples are in customer.env.template.
EXAMPLES = {"DEPLOYMENT_NAMESPACE": "thingworx", "CLUSTER_NAME": "demo-aks", "CLUSTER_DOMAIN": "example.com"}


def read_env(path: Path) -> dict[str, str]:
    """KEY=value and KEY: value, like Helmsman."""
    env = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        m = re.match(r"\s*([A-Za-z_]\w*)\s*[:=]\s*(.*?)\s*$", line)
        if m:
            v = m[2]
            env[m[1]] = v[1:-1] if len(v) > 1 and v[0] == v[-1] and v[0] in "'\"" else re.sub(r"\s+#.*$", "", v)
    return env


def host_template(sample: Path) -> str:
    for name in VALUES:
        if (sample / name).is_file():
            text = (sample / name).read_text(encoding="utf-8")
            m = re.search(r"^ingress:\n(?:(?:[ #].*)?\n)*?  hosts:\n\s*- (\S+)", text, re.M)
            if m:
                return m[1].strip("'\"")
    sys.exit(f"{sample}: no ingress host found")


def url(host: str, env: dict[str, str]) -> str:
    return "https://" + VAR.sub(lambda m: env[m[1]], host) + "/Thingworx/Composer/"


def block(sample: Path) -> str:
    host, env = host_template(sample), read_env(sample / "common.env")
    names = list(dict.fromkeys(VAR.findall(host)))
    examples = [n for n in names if not env.get(n)]
    pattern = "https://" + VAR.sub(lambda m: f"<{m[1]}>", host) + "/Thingworx/Composer/"
    rows = [f"| `{n}` | `{env.get(n) or EXAMPLES[n]}` | " + ("example, set it in `customer.env`" if n in examples
                                                            else "`common.env`") + " |" for n in names]
    intro = ("Example URL. The real one depends on your `customer.env`:" if examples
             else "ThingWorx URL with the values in `common.env`:")
    extra = " -e customer.env" if examples else ""
    folder = "/".join(["project", sample.resolve().parent.name, sample.resolve().name])
    return "\n".join([
        START, intro, "", f"<{url(host, {**EXAMPLES, **{k: v for k, v in env.items() if v}})}>", "",
        f"It is built as `{pattern}`:", "", "| Key | Value | From |", "|-----|-------|------|", *rows, "",
        "After you change a key, show your URL with this command, from the folder that holds `tools/`:", "",
        "```shell", f"python tools/show_url.py {folder}{extra}", "```", END])


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("samples", nargs="+")
    ap.add_argument("-e", "--env", action="append", default=[], help="env file in the sample, read after common.env")
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    old = []
    for sample in (Path(p) for s in a.samples for p in (sorted(glob.glob(s)) or [s])):
        if not (a.write or a.check):
            host, env = host_template(sample), read_env(sample / "common.env")
            for f in a.env:
                env.update(read_env(sample / f))
            missing = [n for n in VAR.findall(host) if not env.get(n)]
            if missing:
                sys.exit(f"{sample}: no value for {', '.join(missing)}")
            print(url(host, env))
            continue
        readme = sample / "README.md"
        text = readme.read_text(encoding="utf-8")
        if text.count(START) != 1 or text.count(END) != 1:
            sys.exit(f"{readme}: the URL-START and URL-END lines are missing")
        new = text[:text.index(START)] + block(sample) + text[text.index(END) + len(END):]
        if new != text:
            old.append(str(readme))
            if a.write:
                readme.write_text(new, encoding="utf-8", newline="\n")
    if a.check and old:
        sys.exit("the URL is out of date, run show_url.py --write: " + ", ".join(old))


if __name__ == "__main__":
    main()
