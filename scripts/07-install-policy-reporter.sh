#!/usr/bin/env bash
# Installs Policy Reporter with its dashboard and the Kyverno plugin. When the
# Slack Secret exists (scripts/set-slack-webhook.sh), alerts are on.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
need helm; use_cluster
[[ -d $POLICY_REPORTER_CHART ]] || { helm repo add policy-reporter https://kyverno.github.io/policy-reporter --force-update; helm repo update policy-reporter; }
args=()
if ! kubectl get secret slack-webhook -n policy-reporter >/dev/null 2>&1; then
  echo "No Slack webhook yet: installing without alerts."
  args+=(--set target.slack.secretRef=)
fi
helm upgrade --install policy-reporter "$POLICY_REPORTER_CHART" --version "$POLICY_REPORTER_CHART_VERSION" \
  --namespace policy-reporter --create-namespace -f helm/policy-reporter-values.yaml "${args[@]}" \
  --wait --timeout 10m >/dev/null
kubectl -n policy-reporter get pods
