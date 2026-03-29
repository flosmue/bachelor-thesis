#!/usr/bin/env bash
set -euo pipefail

MANIFEST_URL="${MANIFEST_URL:-http://192.168.50.11:8080/manifest.yaml}"
KUBELET_DEFAULT="/etc/default/kubelet"

if ! grep -q -- '--manifest-url=' "$KUBELET_DEFAULT"; then
  sed -i -E "s|^(KUBELET_EXTRA_ARGS=\"[^\"]*)\"$|\\1 --manifest-url=${MANIFEST_URL}\"|" "$KUBELET_DEFAULT"
fi

systemctl daemon-reload || true
systemctl restart kubelet || true

exit 0