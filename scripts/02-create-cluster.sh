#!/usr/bin/env bash
# Creates a separate Minikube cluster. Calico is needed: without it Kubernetes
# accepts NetworkPolicies but does not enforce them.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
need minikube docker
minikube start -p "$PROFILE" --driver=docker --cni=calico \
  --kubernetes-version="$KUBERNETES_VERSION" \
  --cpus="$CLUSTER_CPUS" --memory="$CLUSTER_MEMORY"
use_cluster
kubectl -n kube-system rollout status daemonset/calico-node --timeout=10m
kubectl get nodes
