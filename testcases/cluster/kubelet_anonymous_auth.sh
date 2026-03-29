#!/usr/bin/env bash
set -euo pipefail

CONFIG="/var/lib/kubelet/config.yaml"

sed -i -E '/^[[:space:]]*authentication:[[:space:]]*$/,/^[[:space:]]*authorization:[[:space:]]*$/{
  /^[[:space:]]*anonymous:[[:space:]]*$/,/^[[:space:]]*[a-zA-Z0-9_-]+:[[:space:]]*$/{
    s/^([[:space:]]*enabled:[[:space:]]*)false[[:space:]]*$/\1true/
  }
}' "$CONFIG"

systemctl daemon-reload || true
systemctl restart kubelet || true

exit 0