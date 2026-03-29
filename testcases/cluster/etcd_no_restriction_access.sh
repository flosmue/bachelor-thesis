#!/usr/bin/env bash
set -euo pipefail

ETCD_MANIFEST="/etc/kubernetes/manifests/etcd.yaml"
APISERVER_MANIFEST="/etc/kubernetes/manifests/kube-apiserver.yaml"

if [[ -f "$ETCD_MANIFEST" ]]; then
  tmp="$(mktemp)"
  awk '
    /^[[:space:]]*-[[:space:]]*--cert-file=/        { next }
    /^[[:space:]]*-[[:space:]]*--key-file=/         { next }
    /^[[:space:]]*-[[:space:]]*--trusted-ca-file=/  { next }

    /^[[:space:]]*-[[:space:]]*--client-cert-auth=/ {
      match($0, /^[[:space:]]*/)
      indent=substr($0, RSTART, RLENGTH)
      print indent "- --client-cert-auth=false"
      next
    }

    /^[[:space:]]*-[[:space:]]*--listen-client-urls=/ {
      gsub("https://", "http://")
      print
      next
    }
    /^[[:space:]]*-[[:space:]]*--advertise-client-urls=/ {
      gsub("https://", "http://")
      print
      next
    }

    { print }
  ' "$ETCD_MANIFEST" > "$tmp"
  mv "$tmp" "$ETCD_MANIFEST"
fi

if [[ -f "$APISERVER_MANIFEST" ]]; then
  tmp="$(mktemp)"
  awk '
    /^[[:space:]]*-[[:space:]]*--etcd-cafile=/    { next }
    /^[[:space:]]*-[[:space:]]*--etcd-certfile=/  { next }
    /^[[:space:]]*-[[:space:]]*--etcd-keyfile=/   { next }

    /^[[:space:]]*-[[:space:]]*--etcd-servers=/ {
      gsub("https://", "http://")
      print
      next
    }

    { print }
  ' "$APISERVER_MANIFEST" > "$tmp"
  mv "$tmp" "$APISERVER_MANIFEST"
fi

for i in {1..60}; do
  if curl -kfsS --max-time 1 https://127.0.0.1:6443/readyz >/dev/null; then
    exit 0
  fi
  sleep 2
done
exit 0