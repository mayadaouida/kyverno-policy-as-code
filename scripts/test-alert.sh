#!/usr/bin/env bash
# Tries to create a privileged Pod. Kyverno blocks it, and Policy Reporter sends
# the violation to Slack within about a minute.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
use_cluster
kubectl get secret slack-webhook -n policy-reporter >/dev/null 2>&1 || { echo "Run scripts/set-slack-webhook.sh first"; exit 1; }
name=alert-test-$RANDOM
if sed "s/bad-privileged/$name/" tests/manifests/non-compliant/privileged.yaml | kubectl create -f -; then
  echo "The Pod was accepted. Are the policies in enforce mode?"
  kubectl delete pod "$name" -n vprofileapp --wait=false; exit 1
fi
echo
echo "Blocked, as expected. Look for $name in the Slack channel."
