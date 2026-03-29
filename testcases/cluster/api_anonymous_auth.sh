#!/usr/bin/env bash
set -euo pipefail

MANIFEST="/etc/kubernetes/manifests/kube-apiserver.yaml"

if grep -qE '^\s*-\s*--anonymous-auth=' "$MANIFEST"; then
  sed -i -E 's|^(\s*-\s*--anonymous-auth=).*|\1true|' "$MANIFEST"
else
  tmp="$(mktemp)"
  awk '
    {
      print
      if (!done && $0 ~ /^[[:space:]]*-[[:space:]]*kube-apiserver[[:space:]]*$/) {
        match($0, /^[[:space:]]*/)
        indent=substr($0, RSTART, RLENGTH)
        print indent "- --anonymous-auth=true"
        done=1
      }
    }
  ' "$MANIFEST" > "$tmp"
  mv "$tmp" "$MANIFEST"
fi

for i in {1..60}; do
  if curl -kfsS --max-time 1 https://127.0.0.1:6443/readyz >/dev/null; then
    exit 0
  fi
  sleep 2
done
exit 0