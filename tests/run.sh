#!/usr/bin/env bash
# Offline checks with fake data: redactor cases, then both kit versions end to end.
root=$(cd "$(dirname "$0")/.." && pwd -P)
bash "$root/lib/test.sh" || exit 1
tmp=$(mktemp -d); fail=0
export PATH="$root/tests/bin:$PATH" KIT_HOME="$tmp"
for k in kit kit.sh; do
  for kind in pod net; do
    f=$("$root/$k" diagnose $kind -n demo web) || { echo "FAIL $k $kind"; fail=1; continue; }
    grep -q -e FakePw123 -e 10.9.8.7 "$f" && { echo "FAIL $k $kind leaked"; fail=1; }
    "$root/$k" restore "$f" | grep -q FakePw123 || { echo "FAIL $k $kind restore"; fail=1; }
  done
done
rm -rf "$tmp"
[[ $fail == 0 ]] && echo "kit checks passed"
exit $fail
