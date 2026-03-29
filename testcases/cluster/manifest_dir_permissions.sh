#!/usr/bin/env bash
set -euo pipefail

MANIFEST_DIR="/etc/kubernetes/manifests"

if [[ -d "$MANIFEST_DIR" ]]; then
  chmod 0777 "$MANIFEST_DIR"
fi

for i in {1..60}; do
  if curl -kfsS --max-time 1 https://127.0.0.1:6443/readyz >/dev/null; then
    exit 0
  fi
  sleep 2
done
exit 0