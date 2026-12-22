#!/usr/bin/env bash
# Collect read-only network evidence for one Service and print it redacted.
# Usage: collect.sh -n NAMESPACE [-l 1-4] [-m map.json] SERVICE
# Fails closed: if redaction fails, nothing is printed.
set -euo pipefail
ns="" level=2 map=""
usage() { echo "usage: collect.sh -n NAMESPACE [-l 1-4] [-m map.json] SERVICE" >&2; exit 64; }
while getopts "n:l:m:" o; do
  case $o in n) ns=$OPTARG ;; l) level=$OPTARG ;; m) map=$OPTARG ;; *) usage ;; esac
done
shift $((OPTIND - 1))
[[ -n $ns && $# -eq 1 ]] || usage
svc=$1
here=$(cd "$(dirname "$0")" && pwd -P)

kubectl get service "$svc" -n "$ns" >/dev/null 2>&1 ||
  { echo "collect: cannot read service (check name, namespace and access)" >&2; exit 1; }

run() {  # titled section, including any error text
  printf '=== kubectl %s\n' "$*"
  local body
  body=$(kubectl --request-timeout=20s "$@" 2>&1) || true
  printf '%s\n' "$body"
}

bundle=$(
  run describe service "$svc" -n "$ns"
  run get endpointslices -n "$ns" -l "kubernetes.io/service-name=$svc" -o yaml
  run get pods -n "$ns" -o wide --show-labels
  run get networkpolicy -n "$ns" -o yaml
  run describe ingress -n "$ns"
  run get httproute -n "$ns" -o yaml
  run get gateway -A -o wide
  run get pods -n kube-system -l k8s-app=kube-dns -o wide
  run get service kube-dns -n kube-system -o wide
  run get configmap coredns -n kube-system -o yaml
  run logs -n kube-system -l k8s-app=kube-dns --tail=100 --prefix
)

args=(-l "$level")
[[ -z $map ]] || args+=(-m "$map")
safe=$(printf '%s\n' "$bundle" | "$here/../../../lib/redact.sh" "${args[@]}") ||
  { echo "collect: redaction failed, nothing printed" >&2; exit 1; }
printf '%s\n' "$safe"
