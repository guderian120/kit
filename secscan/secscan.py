#!/usr/bin/env python3
"""Run security scanners and merge the failures into one redacted report.

Usage: secscan.py [--k8s] [--cloud aws|azure|gcp]... [--code DIR] [-l 1-4] > report.md
Exit: 0 all requested scans ran, 1 a scan or redaction failed, 2 usage.
A scan that did not run is listed as NOT RUN, never as clean.
"""
import argparse, json, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.realpath(__file__))
ORDER = ["CRITICAL", "HIGH", "MEDIUM", "LOW", "UNKNOWN"]


def scan(cmd, report):
    """Run one scanner and return its parsed JSON report."""
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=sys.stderr)
    with open(report, encoding="utf-8") as fh:
        return json.load(fh)


def kubescape(tmp):
    out = f"{tmp}/ks.json"
    data = scan(["kubescape", "scan", "--format", "json", "--output", out], out)
    for cid, c in data["summaryDetails"]["controls"].items():
        if (c.get("statusInfo", {}).get("status") or c.get("status")) == "failed":
            f = c.get("scoreFactor", 0)
            sev = "CRITICAL" if f >= 9 else "HIGH" if f >= 7 else "MEDIUM" if f >= 4 else "LOW"
            yield sev, "kubescape", cid, c.get("name", ""), "cluster"


def prowler(tmp, cloud):
    cmd = ["prowler", cloud, "-M", "json-ocsf", "-o", tmp, "-F", cloud, "-z"]
    if cloud == "azure":
        cmd.append("--az-cli-auth")
    for f in scan(cmd, f"{tmp}/{cloud}.ocsf.json"):
        if f.get("status_code") == "FAIL":
            sev = str(f.get("severity", "")).upper()
            res = (f.get("resources") or [{}])[0].get("uid", "")
            yield (sev if sev in ORDER else "UNKNOWN", f"prowler-{cloud}",
                   f.get("metadata", {}).get("event_code", ""),
                   f.get("finding_info", {}).get("title", ""), res)


def secrets(tmp, path):
    out = f"{tmp}/bl.json"
    cmd = ["betterleaks", "dir", path, "--redact", "--exit-code", "0",
           "--report-format", "json", "--report-path", out]
    for f in scan(cmd, out) or []:
        # Only location fields are kept; the secret itself is never copied.
        yield ("HIGH", "betterleaks", f.get("RuleID", ""), "possible secret",
               f"{f.get('File', '')}:{f.get('StartLine', '')}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("--k8s", action="store_true")
    ap.add_argument("--cloud", action="append", choices=["aws", "azure", "gcp"], default=[])
    ap.add_argument("--code")
    ap.add_argument("-m", "--map")
    ap.add_argument("-l", "--level", choices=list("1234"), default="2")
    a = ap.parse_args()
    jobs = [("kubescape", kubescape, [])] if a.k8s else []
    jobs += [(f"prowler-{c}", prowler, [c]) for c in a.cloud]
    jobs += [("betterleaks", secrets, [a.code])] if a.code else []
    if not jobs:
        ap.error("choose --k8s, --cloud or --code")

    status, rows, failed = [], [], False
    with tempfile.TemporaryDirectory() as tmp:  # raw reports are deleted
        for name, fn, extra in jobs:
            try:
                found = list(fn(tmp, *extra))
                rows += found
                status.append(f"- {name}: ran, {len(found)} findings")
            except Exception as e:
                failed = True
                status.append(f"- {name}: NOT RUN ({type(e).__name__})")

    rows.sort(key=lambda r: (ORDER.index(r[0]), r[1], r[2], r[4]))
    clean = lambda s: " ".join(str(s).split()).replace("|", "/")
    text = "\n".join(["# Security report", "", *status, "",
                      "| Severity | Tool | Check | Finding | Where |", "|---|---|---|---|---|",
                      *("| " + " | ".join(map(clean, r)) + " |" for r in rows)]) + "\n"
    p = subprocess.run([sys.executable, f"{HERE}/../lib/redact.py", "-l", a.level,
                        *(["-m", a.map] if a.map else [])],
                       input=text.encode(), stdout=subprocess.PIPE)
    if p.returncode:
        print("secscan: redaction failed, nothing printed", file=sys.stderr)
        return 1
    sys.stdout.buffer.write(p.stdout)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
