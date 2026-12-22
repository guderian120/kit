#!/usr/bin/env python3
"""Collect read-only evidence about one pod and print it redacted.

Usage: collect.py -n NAMESPACE [-l 1-4] [-m map.json] POD
Fails closed: if redaction fails, nothing is printed.
"""
import argparse, os, subprocess, sys

HERE = os.path.dirname(os.path.realpath(__file__))


def run(*args):
    """Run kubectl and return a titled section, including any error text."""
    cmd = ["kubectl", "--request-timeout=20s", *args]
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    body = p.stdout.decode("utf-8", "replace").rstrip("\n")
    return f"=== kubectl {' '.join(args)}\n{body}\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("-n", "--namespace", required=True)
    ap.add_argument("-l", "--level", default="2", choices=list("1234"))
    ap.add_argument("-m", "--map")
    ap.add_argument("pod")
    a = ap.parse_args()
    ns = ["-n", a.namespace]

    names = subprocess.run(
        ["kubectl", "get", "pod", a.pod, *ns, "-o",
         "jsonpath={.spec.initContainers[*].name} {.spec.containers[*].name}"],
        capture_output=True, text=True)
    if names.returncode:
        sys.exit("collect: cannot read pod (check name, namespace and access)")

    out = [run("get", "pod", a.pod, *ns, "-o", "wide"),
           run("describe", "pod", a.pod, *ns),
           run("get", "events", *ns, "--field-selector", f"involvedObject.name={a.pod}"),
           run("get", "nodes", "-L", "kubernetes.io/arch")]
    for c in names.stdout.split():
        out.append(run("logs", a.pod, *ns, "-c", c, "--tail=200"))
        out.append(run("logs", a.pod, *ns, "-c", c, "--tail=200", "--previous"))

    cmd = [sys.executable, os.path.join(HERE, "../../../lib/redact.py"), "-l", a.level]
    if a.map:
        cmd += ["-m", a.map]
    p = subprocess.run(cmd, input="".join(out).encode(), stdout=subprocess.PIPE)
    if p.returncode:
        sys.exit("collect: redaction failed, nothing printed")
    sys.stdout.buffer.write(p.stdout)


if __name__ == "__main__":
    main()
