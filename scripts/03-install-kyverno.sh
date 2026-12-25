#!/usr/bin/env bash
# Installs Kyverno in its own namespace and checks Pods and webhooks.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
need helm; use_cluster
[[ -d $KYVERNO_CHART ]] || { helm repo add kyverno https://kyverno.github.io/kyverno/ --force-update; helm repo update kyverno; }
helm upgrade --install kyverno "$KYVERNO_CHART" --version "$KYVERNO_CHART_VERSION" \
  --namespace kyverno --create-namespace -f helm/kyverno-values.yaml ${EXTRA_KYVERNO_ARGS:-} \
  --wait --timeout 15m >/dev/null
echo "== Pods"
kubectl -n kyverno get pods
echo "== Webhooks registered with the API server"
kubectl get validatingwebhookconfigurations,mutatingwebhookconfigurations -o name | grep kyverno
