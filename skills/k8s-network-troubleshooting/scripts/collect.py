#!/usr/bin/env python3
"""Collect read-only network evidence for one Service and print it redacted.

Usage: collect.py -n NAMESPACE [-l 1-4] [-m map.json] SERVICE
Fails closed: if redaction fails, nothing is printed.
"""
import argparse, os, subprocess, sys

HERE = os.path.dirname(os.path.realpath(__file__))


def run(args):
    """Run kubectl and return a titled section, including any error text."""
    p = subprocess.run(["kubectl", "--request-timeout=20s", *args.split()],
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    body = p.stdout.decode("utf-8", "replace").rstrip("\n")
    return f"=== kubectl {args}\n{body}\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("-n", "--namespace", required=True)
    ap.add_argument("-l", "--level", default="2", choices=list("1234"))
    ap.add_argument("-m", "--map")
    ap.add_argument("service")
    a = ap.parse_args()
    ns, svc = a.namespace, a.service

    if subprocess.run(["kubectl", "get", "service", svc, "-n", ns], capture_output=True).returncode:
        sys.exit("collect: cannot read service (check name, namespace and access)")

    commands = [
        f"describe service {svc} -n {ns}",
        f"get endpointslices -n {ns} -l kubernetes.io/service-name={svc} -o yaml",
        f"get pods -n {ns} -o wide --show-labels",
        f"get networkpolicy -n {ns} -o yaml",
        f"describe ingress -n {ns}",
        f"get httproute -n {ns} -o yaml",
        "get gateway -A -o wide",
        "get pods -n kube-system -l k8s-app=kube-dns -o wide",
        "get service kube-dns -n kube-system -o wide",
        "get configmap coredns -n kube-system -o yaml",
        "logs -n kube-system -l k8s-app=kube-dns --tail=100 --prefix",
    ]
    bundle = "".join(map(run, commands))

    cmd = [sys.executable, os.path.join(HERE, "../../../lib/redact.py"), "-l", a.level]
    if a.map:
        cmd += ["-m", a.map]
    p = subprocess.run(cmd, input=bundle.encode(), stdout=subprocess.PIPE)
    if p.returncode:
        sys.exit("collect: redaction failed, nothing printed")
    sys.stdout.buffer.write(p.stdout)


if __name__ == "__main__":
    main()
