#!/usr/bin/env bash
# Checks the acceptance criteria on the running cluster. Run it after
# "06-apply-policies.sh enforce". It cleans up what it creates.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
use_cluster
ns=acceptance-$RANDOM
failed=0
ok()  { echo "  PASS  $1"; }
bad() { echo "  FAIL  $1"; failed=1; }
check() { if [[ $2 == "$3" ]]; then ok "$1: $2"; else bad "$1: expected '$3', got '$2'"; fi; }
wait_for() { local _; for _ in {1..30}; do kubectl get "$@" >/dev/null 2>&1 && return 0; sleep 2; done; return 1; }
trap 'kubectl delete namespace $ns --ignore-not-found --wait=false >/dev/null' EXIT

echo "== Setup. Kyverno runs with several replicas"
n=$(kubectl -n kyverno get deployment kyverno-admission-controller -o jsonpath='{.status.readyReplicas}')
if (( n >= 2 )); then ok "$n admission controller replicas ready"; else bad "only $n replica ready"; fi

echo "== Criterion 1. Admission enforcement in vprofileapp"
# file : rule that has to block it
for t in privileged:privileged-containers privilege-escalation:privilege-escalation \
         root-user:run-as-user-not-zero root-allowed:run-as-non-root \
         no-resources:requests-and-limits untrusted-registry:trusted-registries \
         untrusted-docker-hub:trusted-registries latest-tag:fixed-image-tag \
         host-namespaces:host-namespaces host-path:host-path; do
  file=${t%%:*} rule=${t##*:}
  if out=$(kubectl create --dry-run=server -f "tests/manifests/non-compliant/$file.yaml" 2>&1); then
    bad "$file was accepted"
  elif grep -q "$rule:" <<<"$out"; then
    ok "$file denied"
    grep -A3 "$rule:" <<<"$out" | tr '\n' ' ' | sed -E "s/ +/ /g; s/^ ?/        /"; echo
  else
    bad "$file was denied, but not by $rule: $out"
  fi
done
if kubectl create --dry-run=server -f tests/manifests/compliant/ >/dev/null; then ok "compliant Pod and Deployment accepted"; else bad "compliant manifests denied"; fi

echo "== Criterion 3. A new namespace gets its baseline ($ns)"
kubectl create namespace $ns >/dev/null
for r in networkpolicy/default-deny-all resourcequota/default-quota limitrange/default-limits secret/registry-credentials; do
  if wait_for "$r" -n $ns; then ok "$r created"; else bad "$r missing"; fi
done
same=$(kubectl get secret registry-credentials -n $ns -o jsonpath='{.data}')
[[ $same == "$(kubectl get secret registry-credentials -n platform-config -o jsonpath='{.data}')" ]] \
  && ok "the copied Secret equals its source" || bad "the copied Secret differs from its source"
kubectl delete networkpolicy default-deny-all -n $ns >/dev/null; sleep 2
if wait_for networkpolicy/default-deny-all -n $ns; then ok "a deleted NetworkPolicy comes back"; else bad "the deleted NetworkPolicy did not come back"; fi

echo "== Criterion 2. Secure defaults are added to a bare Pod"
kubectl run bare -n $ns --image=busybox:1.37 --restart=Never -- sleep 5 >/dev/null
get() { kubectl get pod bare -n $ns -o jsonpath="$1"; }
check "runAsNonRoot"             "$(get '{.spec.securityContext.runAsNonRoot}')" true
check "allowPrivilegeEscalation" "$(get '{.spec.containers[0].securityContext.allowPrivilegeEscalation}')" false
check "readOnlyRootFilesystem"   "$(get '{.spec.containers[0].securityContext.readOnlyRootFilesystem}')" true
check "requests cpu/memory"      "$(get '{.spec.containers[0].resources.requests.cpu}/{.spec.containers[0].resources.requests.memory}')" 50m/64Mi
check "limits cpu/memory"        "$(get '{.spec.containers[0].resources.limits.cpu}/{.spec.containers[0].resources.limits.memory}')" 250m/256Mi
check "labels team/environment"  "$(get '{.metadata.labels.team}/{.metadata.labels.environment}')" devops/dev

echo "== Criterion 4. Policy reports"
for _ in {1..30}; do
  new=$(kubectl get policyreports -n $ns -o jsonpath='{.items[?(@.scope.name=="bare")].summary.pass}'); [[ -n $new ]] && break; sleep 2
done
[[ -n $new ]] && ok "report for the new Pod ($new rules passed)" || bad "no report for the new Pod"
run=$(kubectl get policyreports -n vprofileapp -o jsonpath='{.items[?(@.scope.name=="mariadb")].summary.pass}')
[[ -n $run ]] && ok "report for MariaDB, which ran before the policies ($run rules passed)" || bad "no report for MariaDB"
if [[ -n $(kubectl -n policy-reporter get deployment policy-reporter-ui -o jsonpath='{.status.readyReplicas}') ]]; then ok "Policy Reporter dashboard is running"; else bad "Policy Reporter dashboard is not running"; fi
if kubectl get secret slack-webhook -n policy-reporter >/dev/null 2>&1; then
  echo "  INFO  Slack is configured. Run scripts/test-alert.sh and look at your channel."
else
  bad "no Slack webhook yet: run scripts/set-slack-webhook.sh"
fi

echo "== Criterion 5. Policy-as-code"
if bash validate-policies.sh >/dev/null; then ok "validate-policies.sh"; else bad "validate-policies.sh"; fi
if kubectl diff -k environments/enforce >/dev/null 2>&1; then ok "the cluster matches environments/enforce in Git"; else bad "the cluster differs from Git: kubectl diff -k environments/enforce"; fi

echo
if (( failed )); then echo "RESULT: FAILED"; exit 1; fi
echo "RESULT: all acceptance criteria passed"
