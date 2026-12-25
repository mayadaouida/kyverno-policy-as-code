# Shared settings. The other scripts read this file.
PROFILE=${PROFILE:-kyverno}              # Minikube profile
KUBERNETES_VERSION=v1.34.3
CLUSTER_MEMORY=${CLUSTER_MEMORY:-4600}   # MB
CLUSTER_CPUS=${CLUSTER_CPUS:-4}

# Kyverno chart 3.9.2 = Kyverno 1.19.2. Version 1.20 no longer runs ClusterPolicy.
KYVERNO_VERSION=v1.19.2
KYVERNO_CHART_VERSION=3.9.2
POLICY_REPORTER_CHART_VERSION=3.11.2
HELM_VERSION=v3.19.0

APP_IMAGE=vprofile.local/tomcat:1.0

need() { # stops with a clear message when a tool is missing
  local t
  for t in "$@"; do
    command -v "$t" >/dev/null || { echo "Missing tool: $t. Run scripts/01-install-tools.sh"; exit 1; }
  done
}

KYVERNO_CHART=${KYVERNO_CHART:-kyverno/kyverno}
POLICY_REPORTER_CHART=${POLICY_REPORTER_CHART:-policy-reporter/policy-reporter}
CONTEXT=${CONTEXT:-$PROFILE}

use_cluster() { # makes sure we never touch another cluster, such as the AWX one
  need kubectl
  kubectl config use-context "$CONTEXT" >/dev/null 2>&1 || {
    echo "No cluster named '$CONTEXT'. Run scripts/02-create-cluster.sh first."; exit 1; }
  kubectl get --raw=/readyz >/dev/null || {
    echo "Cluster '$CONTEXT' does not answer. Start it: minikube start -p $PROFILE"; exit 1; }
}

# Hides the Kyverno notice about ClusterPolicy on every command (see README, Versions)
kubectl() { command kubectl "$@" 2> >(grep -v 'is deprecated and will be removed' >&2); }
