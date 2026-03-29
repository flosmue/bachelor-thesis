#!/usr/bin/env bash
set -euo pipefail

CONFIG="/var/lib/kubelet/config.yaml"

tmp="$(mktemp)"
awk '
  BEGIN { found=0 }
  /^[[:space:]]*readOnlyPort:[[:space:]]*/ {
    match($0, /^[[:space:]]*/)
    indent=substr($0, RSTART, RLENGTH)
    print indent "readOnlyPort: 10255"
    found=1
    next
  }
  { print }
  END {
    if (!found) {
      print ""
      print "readOnlyPort: 10255"
    }
  }
' "$CONFIG" > "$tmp"
mv "$tmp" "$CONFIG"

systemctl daemon-reload || true
systemctl restart kubelet || true

exit 0