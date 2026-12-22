#!/usr/bin/env bash
# Bash version of kit. Same commands:
#   kit.sh diagnose pod|net -n NS [-l 1-4] NAME
#   kit.sh scan [--k8s] [--cloud aws|azure|gcp] [--code DIR] [-l 1-4]
#   kit.sh redact [-l 1-4] FILE
#   kit.sh restore INCIDENT_DIR/answer.txt
#   kit.sh test
# Folders go in ./incidents, or $KIT_HOME if set.
set -uo pipefail
root=$(cd "$(dirname "$0")" && pwd -P)
usage() { sed -n '2,8p' "$0" >&2; exit 2; }

incident() {  # label, output name, script, args...
  local label=$1 name=$2 script=$3 base=${KIT_HOME:-incidents} d rc=0
  shift 3
  umask 077
  mkdir -p "$base" && d=$(mktemp -d "$base/$(date +%Y%m%d-%H%M%S)-$label-XXXXXX") || exit 1
  "$root/$script" -m "$d/map.json" "$@" >"$d/$name" || rc=$?
  if [[ ! -s $d/$name ]]; then
    rm -rf "$d"; exit $((rc ? rc : 1))
  fi
  printf '# Incident notes\nCause:\nHow verified:\nFix:\nRollback:\nLesson:\n' >"$d/notes.md"
  echo "$d/$name"
  exit "$rc"
}

case ${1-} in
  diagnose)
    [[ $# -gt 2 ]] || usage
    case $2 in pod) s=k8s-pod-troubleshooting ;; net) s=k8s-network-troubleshooting ;; *) usage ;; esac
    label=$2; shift 2
    incident "$label" evidence.txt "skills/$s/scripts/collect.sh" "$@" ;;
  scan) [[ $# -gt 1 ]] || usage; shift; incident scan report.md secscan/secscan.sh "$@" ;;
  redact) [[ $# -gt 1 ]] || usage; shift; incident redact evidence.txt lib/redact.sh -l 2 "$@" ;;
  restore) [[ $# -eq 2 ]] || usage
    exec "$root/lib/redact.sh" -u -m "$(dirname "$2")/map.json" "$2" ;;
  test) exec bash "$root/tests/run.sh" ;;
  *) usage ;;
esac
