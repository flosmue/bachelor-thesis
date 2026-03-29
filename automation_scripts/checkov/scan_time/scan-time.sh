#!/usr/bin/env bash
set -euo pipefail

TIMEOUT="30m"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST="${SCRIPT_DIR}/checkov.yaml"

echo "Startzeit setzen und Job anwenden ..."
START_TS=$(date +%s.%N)

kubectl apply -f "$MANIFEST"

echo "Warte auf Abschluss des Jobs ..."
kubectl -n checkov wait --for=condition=complete job/checkov --timeout="$TIMEOUT"

END_TS=$(date +%s.%N)
DURATION=$(awk "BEGIN {printf \"%.3f\", $END_TS - $START_TS}")
echo "Gesamtdauer vom apply bis Job Completed: ${DURATION} Sekunden"

kubectl delete -f "$MANIFEST"