#!/usr/bin/env bash
# Reads the policy reports in the terminal.
#   reports.sh            pass / fail / skip per resource
#   reports.sh failures   every failed rule. ReplicaSets are left out: their
#                         Deployment is listed, and old ones stay for rollbacks.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
use_cluster
# Reports about blocked requests (source "Kyverno Event") are history, not state
label=app.kubernetes.io/managed-by=kyverno
if [[ ${1:-} == failures ]]; then
  kubectl get policyreports,clusterpolicyreports -A -l $label -o go-template='{{range .items}}{{$s := .scope}}{{range .results}}{{if eq .result "fail"}}{{$s.namespace}}{{"\t"}}{{$s.kind}}/{{$s.name}}{{"\t"}}{{.policy}}{{"\t"}}{{.rule}}{{"\t"}}{{.severity}}{{"\n"}}{{end}}{{end}}{{end}}' \
    | grep -v $'\tReplicaSet/' | sort || true
else
  kubectl get policyreports -A -l $label \
    -o custom-columns='NAMESPACE:.metadata.namespace,KIND:.scope.kind,NAME:.scope.name,PASS:.summary.pass,FAIL:.summary.fail,WARN:.summary.warn,ERROR:.summary.error,SKIP:.summary.skip'
fi
