#!/usr/bin/env bash
# Deletes the whole Minikube cluster of this project, including its data.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
need minikube
read -rp "Delete the Minikube cluster '$PROFILE' and everything in it? Type yes: " a
[[ $a == yes ]] && minikube delete -p "$PROFILE" || echo "Nothing was deleted"
