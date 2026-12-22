#!/usr/bin/env bash
# Bash version of secscan.py. Needs jq, perl and the scanners you select.
# Usage: secscan.sh [--k8s] [--cloud aws|azure|gcp]... [--code DIR] [-l 1-4] > report.md
# Exit: 0 all requested scans ran, 1 a scan or redaction failed, 2 usage.
set -uo pipefail
usage() { sed -n '3p' "$0" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
k8s=0 code="" level=2 map="" clouds=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --k8s) k8s=1; shift ;;
    --cloud) [[ ${2-} =~ ^(aws|azure|gcp)$ ]] || usage; clouds+=("$2"); shift 2 ;;
    --code) [[ -n ${2-} ]] || usage; code=$2; shift 2 ;;
    -l) [[ ${2-} =~ ^[1-4]$ ]] || usage; level=$2; shift 2 ;;
    -m) [[ -n ${2-} ]] || usage; map=$2; shift 2 ;;
    *) usage ;;
  esac
done
[[ $k8s == 1 || -n $code || ${#clouds[@]} -gt 0 ]] || usage
command -v jq >/dev/null || { echo "secscan: jq is required" >&2; exit 1; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT    # raw reports are deleted
: >"$tmp/rows"; status="" failed=0

record() {  # name, exit code of the scan-and-parse step
  if [[ $2 == 0 ]]; then
    cat "$tmp/one" >>"$tmp/rows"
    status+="- $1: ran, $(wc -l <"$tmp/one" | tr -d ' ') findings"$'\n'
  else
    failed=1; status+="- $1: NOT RUN"$'\n'
  fi
}
# Shared jq: rank and clean each finding into "rank<TAB>table row".
row='def row(s;t;c;f;w): s as $s | (["CRITICAL","HIGH","MEDIUM","LOW","UNKNOWN"]|index($s)//4) as $r
  | "\($r)\t| " + ([["CRITICAL","HIGH","MEDIUM","LOW","UNKNOWN"][$r],t,c,f,w]
  | map(tostring|gsub("\\s+";" ")|gsub("\\|";"/")) | join(" | ")) + " |";'

if [[ $k8s == 1 ]]; then
  kubescape scan --format json --output "$tmp/ks.json" >/dev/null &&
    jq -r "$row"' .summaryDetails.controls | to_entries[]
      | select((.value.statusInfo.status // .value.status)=="failed")
      | (.value.scoreFactor // 0) as $f
      | row(if $f>=9 then "CRITICAL" elif $f>=7 then "HIGH" elif $f>=4 then "MEDIUM" else "LOW" end;
            "kubescape"; .key; .value.name // ""; "cluster")' "$tmp/ks.json" >"$tmp/one"
  record kubescape $?
fi
for c in ${clouds[@]+"${clouds[@]}"}; do
  extra=(); [[ $c != azure ]] || extra=(--az-cli-auth)
  prowler "$c" -M json-ocsf -o "$tmp" -F "$c" -z ${extra[@]+"${extra[@]}"} >/dev/null &&
    jq -r --arg t "prowler-$c" "$row"' .[] | select(.status_code=="FAIL")
      | row(.severity // "" | ascii_upcase; $t; .metadata.event_code // "";
            .finding_info.title // ""; .resources[0].uid // "")' "$tmp/$c.ocsf.json" >"$tmp/one"
  record "prowler-$c" $?
done
if [[ -n $code ]]; then
  betterleaks dir "$code" --redact --exit-code 0 --report-format json \
    --report-path "$tmp/bl.json" >/dev/null && [[ -s $tmp/bl.json ]] &&
    jq -r "$row"' .[]? | row("HIGH"; "betterleaks"; .RuleID // ""; "possible secret";
      "\(.File):\(.StartLine)")' "$tmp/bl.json" >"$tmp/one"
  record betterleaks $?
fi

report=$(
  printf '# Security report\n\n%s\n' "$status"
  printf '| Severity | Tool | Check | Finding | Where |\n|---|---|---|---|---|\n'
  LC_ALL=C sort "$tmp/rows" | cut -f2-
)
safe=$(printf '%s\n' "$report" | "$here/../lib/redact.sh" -l "$level" ${map:+-m "$map"}) ||
  { echo "secscan: redaction failed, nothing printed" >&2; exit 1; }
printf '%s\n' "$safe"
exit "$failed"
