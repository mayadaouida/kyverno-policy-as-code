#!/usr/bin/env bash
# Tests every policy with the Kyverno CLI. No cluster is needed.
#   1. kyverno test   the expected result of every rule
#   2. kyverno apply  the application and the compliant manifests must pass, and
#                     every non-compliant manifest must be rejected
# Exits with an error at the first group that fails, so it can guard a pull request.
set -euo pipefail
cd "$(dirname "$0")" && source scripts/config.sh
need kyverno kubectl

tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
failed=0
ok()  { echo "  PASS  $1"; }
bad() { echo "  FAIL  $1"; failed=1; }

# Runs kyverno apply and prints its summary line, for example
# "pass: 40, fail: 0, warn: 0, error: 0, skip: 2"
summary() {
  kyverno apply policies/validate/*.yaml --exception policies/exceptions/node-exporter.yaml \
    --resource "$1" >"$tmp/out" 2>&1 || true
  grep -E '^pass: ' "$tmp/out" || echo "no summary"
}

echo "== 1. Unit tests (kyverno test)"
if kyverno test tests --remove-color >"$tmp/test" 2>&1; then
  ok "$(grep 'Test Summary' "$tmp/test")"
else
  cat "$tmp/test"; bad "kyverno test"
fi

echo "== 2. Compliant manifests must be accepted (kyverno apply)"
kubectl kustomize application > "$tmp/application.yaml"
for f in "$tmp/application.yaml" observability/*.yaml demo/legacy-app-fixed.yaml tests/manifests/compliant/*.yaml; do
  s=$(summary "$f")
  if [[ $s =~ ^pass:\ [1-9] && $s == *"fail: 0,"* && $s == *"error: 0,"* ]]; then
    ok "$(basename "$f")  ($s)"
  else
    cat "$tmp/out"; bad "$(basename "$f")  ($s)"
  fi
done

echo "== 3. Non-compliant manifests must be rejected (kyverno apply)"
for f in tests/manifests/non-compliant/*.yaml demo/legacy-app.yaml; do
  s=$(summary "$f")
  if [[ $s =~ fail:\ [1-9] && $s == *"error: 0,"* ]]; then
    ok "$(basename "$f") rejected  ($s)"
  else
    cat "$tmp/out"; bad "$(basename "$f") was NOT rejected  ($s)"
  fi
done

echo "== 4. The enforce environment blocks with every rule"
kubectl kustomize environments/enforce > "$tmp/enforce.yaml"
if grep -q 'failureAction: Enforce' "$tmp/enforce.yaml" && ! grep -q 'failureAction: Audit' "$tmp/enforce.yaml"; then
  ok "$(grep -c 'failureAction: Enforce' "$tmp/enforce.yaml") rules set to Enforce"
else
  bad "a rule is still in Audit mode in environments/enforce"
fi

echo
if (( failed )); then echo "RESULT: FAILED"; exit 1; fi
echo "RESULT: all policy checks passed"
