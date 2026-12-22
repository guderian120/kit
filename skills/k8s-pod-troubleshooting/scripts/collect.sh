#!/usr/bin/env bash
# Collect read-only evidence about one pod and print it redacted.
# Usage: collect.sh -n NAMESPACE [-l 1-4] [-m map.json] POD
# Fails closed: if redaction fails, nothing is printed.
set -euo pipefail
ns="" level=2 map=""
usage() { echo "usage: collect.sh -n NAMESPACE [-l 1-4] [-m map.json] POD" >&2; exit 64; }
while getopts "n:l:m:" o; do
  case $o in n) ns=$OPTARG ;; l) level=$OPTARG ;; m) map=$OPTARG ;; *) usage ;; esac
done
shift $((OPTIND - 1))
[[ -n $ns && $# -eq 1 ]] || usage
pod=$1
here=$(cd "$(dirname "$0")" && pwd -P)

run() {  # titled section, including any error text
  printf '=== kubectl %s\n' "$*"
  local body
  body=$(kubectl --request-timeout=20s "$@" 2>&1) || true
  printf '%s\n' "$body"
}

names=$(kubectl get pod "$pod" -n "$ns" -o \
  'jsonpath={.spec.initContainers[*].name} {.spec.containers[*].name}' 2>/dev/null) ||
  { echo "collect: cannot read pod (check name, namespace and access)" >&2; exit 1; }

bundle=$(
  run get pod "$pod" -n "$ns" -o wide
  run describe pod "$pod" -n "$ns"
  run get events -n "$ns" --field-selector "involvedObject.name=$pod"
  run get nodes -L kubernetes.io/arch
  for c in $names; do
    run logs "$pod" -n "$ns" -c "$c" --tail=200
    run logs "$pod" -n "$ns" -c "$c" --tail=200 --previous
  done
)

args=(-l "$level")
[[ -z $map ]] || args+=(-m "$map")
safe=$(printf '%s\n' "$bundle" | "$here/../../../lib/redact.sh" "${args[@]}") ||
  { echo "collect: redaction failed, nothing printed" >&2; exit 1; }
printf '%s\n' "$safe"
