#!/usr/bin/env bash
# Applies the policies to the cluster:  06-apply-policies.sh audit | enforce
# Git is the source of truth, so it refuses to run with changes that are not
# merged into main. SKIP_GIT_CHECK=1 turns this off for a first local try.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
mode=${1:-}
[[ $mode == audit || $mode == enforce ]] || { echo "Usage: $0 audit|enforce"; exit 1; }
use_cluster

if [[ ${SKIP_GIT_CHECK:-0} != 1 ]]; then
  need git
  git fetch --quiet origin main
  if [[ -n $(git status --porcelain) || $(git rev-parse HEAD) != $(git rev-parse origin/main) ]]; then
    echo "Stopped: this folder is not identical to origin/main."
    echo "Commit the change on a branch, open a pull request, merge it, then: git switch main && git pull"
    exit 1
  fi
  echo "Applying commit $(git rev-parse --short HEAD) of main"
fi

bash validate-policies.sh

if [[ $mode == enforce ]]; then
  failures=$(bash scripts/reports.sh failures)
  if [[ -n $failures ]]; then
    echo "Stopped: fix these violations first, or approve an exception:"
    echo "$failures"
    exit 1
  fi
fi

kubectl apply -k "environments/$mode"
kubectl wait --for=condition=Ready clusterpolicy --all --timeout=3m >/dev/null
echo
kubectl get clusterpolicy
echo
echo "Mode of the validate rules:"
kubectl get clusterpolicy -o jsonpath='{range .items[*]}{range .spec.rules[?(@.validate)]}{.validate.failureAction}{"\t"}{.name}{"\n"}{end}{end}'
