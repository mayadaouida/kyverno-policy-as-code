#!/usr/bin/env bash
# Builds the Tomcat image and loads it into the cluster. No registry is needed.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
need docker minikube
docker build -t "$APP_IMAGE" application/image
minikube image load -p "$PROFILE" "$APP_IMAGE"
minikube image ls -p "$PROFILE" | grep "$APP_IMAGE"
