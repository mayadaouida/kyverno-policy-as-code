#!/usr/bin/env bash
# Stores the Slack webhook in a Secret and turns the alerts on. The address is a
# password: it is typed hidden and never saved in a file or in Git.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
use_cluster
read -rsp "Paste the Slack webhook URL (it stays hidden) and press Enter: " url; echo
url=${url//[[:space:]]/}
[[ $url == https://hooks.slack.com/* ]] || { echo "That is not a Slack webhook. It starts with https://hooks.slack.com/"; exit 1; }
kubectl create namespace policy-reporter --dry-run=client -o yaml | kubectl apply -f - >/dev/null
printf %s "$url" | kubectl create secret generic slack-webhook -n policy-reporter \
  --from-file=webhook=/dev/stdin --dry-run=client -o yaml | kubectl apply -f - >/dev/null
echo "Saved."
bash scripts/07-install-policy-reporter.sh
kubectl -n policy-reporter rollout restart deployment/policy-reporter
kubectl -n policy-reporter rollout status deployment/policy-reporter --timeout=5m
