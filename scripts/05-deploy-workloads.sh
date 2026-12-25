#!/usr/bin/env bash
# Deploys the workloads BEFORE the policies, the way most real clusters look:
# the vProfile application, the monitoring and one old, insecure application.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
use_cluster
pw() { openssl rand -hex 16; }
have() { kubectl get secret "$2" -n "$1" >/dev/null 2>&1; }

kubectl apply -f platform/namespaces.yaml -f application/namespace.yaml

# Passwords are random and never written to a file. A Secret that exists is kept,
# because the databases remember their first password.
have vprofileapp mariadb-secret || kubectl create secret generic mariadb-secret -n vprofileapp \
  --from-literal=username=vprofile --from-literal=password="$(pw)" --from-literal=root-password="$(pw)"
have vprofileapp rabbitmq-secret || kubectl create secret generic rabbitmq-secret -n vprofileapp \
  --from-literal=username=vprofile --from-literal=password="$(pw)"

# The Secret that Kyverno copies into every namespace. The images of this project
# are public, so placeholder values are fine for the lab.
have platform-config registry-credentials || kubectl create secret docker-registry registry-credentials \
  -n platform-config --docker-server="${REGISTRY_SERVER:-registry.example.com}" \
  --docker-username="${REGISTRY_USER:-demo}" --docker-password="${REGISTRY_PASSWORD:-$(pw)}"

kubectl apply -k application
kubectl apply -f observability/
kubectl apply -f demo/legacy-app.yaml
for w in statefulset/mariadb statefulset/rabbitmq deployment/memcached deployment/tomcat deployment/legacy-web; do
  kubectl -n vprofileapp rollout status "$w" --timeout=15m
done
kubectl -n observability rollout status deployment/prometheus --timeout=10m
kubectl -n vprofileapp get pods
