#!/usr/bin/env bash
# Replaces the old application with the version that follows the policies
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
use_cluster
kubectl apply -f demo/legacy-app-fixed.yaml
kubectl -n vprofileapp rollout status deployment/legacy-web --timeout=10m
echo "Waiting for the next policy report (up to 3 minutes)"
for _ in {1..18}; do
  [[ -z $(bash scripts/reports.sh failures) ]] && { echo "No violations left"; exit 0; }
  sleep 10
done
echo "Still failing:"; bash scripts/reports.sh failures
