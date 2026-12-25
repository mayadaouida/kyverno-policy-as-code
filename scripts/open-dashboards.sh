#!/usr/bin/env bash
# Opens the dashboards to the Windows browser until you press Ctrl+C
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
use_cluster
ip=$(hostname -I | tr ' ' '\n' | grep '^192\.168\.56\.' || hostname -I | awk '{print $1}')
trap 'kill $(jobs -p) 2>/dev/null' EXIT
kubectl port-forward --address 0.0.0.0 -n policy-reporter svc/policy-reporter-ui 8082:8080 >/dev/null &
kubectl port-forward --address 0.0.0.0 -n observability  svc/prometheus 9090:9090 >/dev/null &
kubectl port-forward --address 0.0.0.0 -n vprofileapp    svc/tomcat 8080:80 >/dev/null &
sleep 3
echo "Policy Reporter: http://$ip:8082"
echo "Prometheus:      http://$ip:9090"
echo "vProfile:        http://$ip:8080   (admin_vp / admin_vp)"
echo "Press Ctrl+C to stop"
wait
