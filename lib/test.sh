#!/usr/bin/env bash
# Each case: level | input | string that must NOT survive. All values are fake.
# Checks both versions redact it, agree with each other, and restore exactly.
cd "$(dirname "$0")"
pass=0 fail=0 tmp=$(mktemp -d)
while IFS='|' read -r level input secret; do
  py=$(printf '%s' "$input" | python3 redact.py -l "$level" -m "$tmp/p.json")
  sh=$(printf '%s' "$input" | ./redact.sh -l "$level" -m "$tmp/s.json")
  back1=$(printf '%s' "$py" | python3 redact.py -u -m "$tmp/p.json")
  back2=$(printf '%s' "$sh" | ./redact.sh -u -m "$tmp/s.json")
  if [[ $py == "$sh" && $py != *"$secret"* && $back1 == "$input" && $back2 == "$input" ]]; then
    pass=$((pass+1))
  else
    fail=$((fail+1)); echo "FAIL L$level: $input -> py=$py sh=$sh"
  fi
done <<'CASES'
4|key AKIAIOSFODNN7EXAMPLE used|AKIAIOSFODNN7EXAMPLE
4|aws_secret_access_key = wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY|wJalrXUtnFEMI
4|DefaultEndpointsProtocol=https;AccountKey=ZmFrZWtleWZha2VrZXlmYWtla2V5ZmFrZQ==;x|ZmFrZWtley
4|gcp AIzaSyA1234567890abcdefghijklmnopqrstuv|AIzaSyA123
3|postgres://admin:S3cretPw@db:5432/app|S3cretPw
3|password: "two words here"|two words
3|Authorization: Bearer abcdef1234567890abcdef|abcdef1234567890
3|helm upgrade --password hunter2xyz|hunter2xyz
2|mail ama@example.com from 10.20.30.40|10.20.30.40
2|peer fd00::1a2b up|fd00::1a2b
1|curl https://api.acme.internal/v1|acme
1|arn:aws:iam::123456789012:role/prod-admin|123456789012
1|/subscriptions/1111aaaa-22bb-33cc-44dd-555555eeeeee/resourceGroups/rg-pay|rg-pay
1|gcloud compute instances list --project acme-prod-42|acme-prod
1|kubectl get pods -n payments|payments
1|node aks-nodepool1-123-vmss000000 NotReady|aks-nodepool1
CASES
if printf 'kind: Secret\n' | python3 redact.py >/dev/null 2>&1; then fail=$((fail+1)); else pass=$((pass+1)); fi
if printf 'kind: Secret\n' | ./redact.sh >/dev/null 2>&1; then fail=$((fail+1)); else pass=$((pass+1)); fi
rm -rf "$tmp"; echo "passed=$pass failed=$fail"; [[ $fail == 0 ]]
