#!/usr/bin/env bash
# Installs the missing tools on Ubuntu: helm and the Kyverno CLI.
set -euo pipefail
cd "$(dirname "$0")/.." && source scripts/config.sh
need curl tar docker kubectl minikube
arch=$(dpkg --print-architecture)   # amd64 or arm64
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

if command -v helm >/dev/null; then echo "helm is already installed"; else
  curl -fsSL "https://get.helm.sh/helm-$HELM_VERSION-linux-$arch.tar.gz" | tar -xz -C "$tmp"
  sudo install "$tmp/linux-$arch/helm" /usr/local/bin/helm
fi

# The CLI has to match the version in the cluster
if kyverno version 2>/dev/null | grep -q "Version: ${KYVERNO_VERSION#v}"; then
  echo "kyverno CLI $KYVERNO_VERSION is already installed"
else
  [[ $arch == amd64 ]] && k=x86_64 || k=$arch
  file="kyverno-cli_${KYVERNO_VERSION}_linux_$k.tar.gz"
  base="https://github.com/kyverno/kyverno/releases/download/$KYVERNO_VERSION"
  curl -fsSL -o "$tmp/$file" "$base/$file"
  curl -fsSL "$base/checksums.txt" | grep " $file\$" > "$tmp/sum"
  (cd "$tmp" && sha256sum -c sum && tar -xzf "$file" kyverno)
  sudo install "$tmp/kyverno" /usr/local/bin/kyverno
fi
helm version --short
kyverno version
