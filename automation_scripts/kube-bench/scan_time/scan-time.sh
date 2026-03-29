#!/usr/bin/env bash
set -euo pipefail

JOBS=(
  "kube-bench-master"
  "kube-bench-worker-node01"
  "kube-bench-worker-node02"
)

TIMEOUT="30m"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST="${SCRIPT_DIR}/kube-bench.yaml"

echo "Startzeit setzen und Jobs anwenden ..."
START_TS=$(date +%s.%N)

kubectl apply -f "$MANIFEST"

echo "Warte auf Abschluss aller drei Jobs ..."
kubectl -n tc wait \
  --for=condition=complete \
  --timeout="$TIMEOUT" \
  "job/${JOBS[0]}" \
  "job/${JOBS[1]}" \
  "job/${JOBS[2]}"

END_TS=$(date +%s.%N)
DURATION=$(awk "BEGIN {printf \"%.3f\", $END_TS - $START_TS}")
echo "Gesamtdauer vom apply bis letzter Job Completed: ${DURATION} Sekunden"

kubectl delete -f "$MANIFEST"