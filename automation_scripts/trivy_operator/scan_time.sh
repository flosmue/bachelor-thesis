#!/usr/bin/env bash
set -euo pipefail

TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-1800}"

namespaced=(
  vulnerabilityreports
  configauditreports
  exposedsecretreports
  rbacassessmentreports
  infraassessmentreports
)
clusterwide=(
  clustervulnerabilityreports
  clusterinfraassessmentreports
  clusterrbacassessmentreports
)

count_reports() {
  (
    kubectl get vulnerabilityreports -A --no-headers 2>/dev/null | wc -l
    kubectl get configauditreports -A --no-headers 2>/dev/null | wc -l
    kubectl get exposedsecretreports -A --no-headers 2>/dev/null | wc -l
    kubectl get rbacassessmentreports -A --no-headers 2>/dev/null | wc -l
    kubectl get infraassessmentreports -A --no-headers 2>/dev/null | wc -l
    kubectl get clustervulnerabilityreports --no-headers 2>/dev/null | wc -l
    kubectl get clusterinfraassessmentreports --no-headers 2>/dev/null | wc -l
    kubectl get clusterrbacassessmentreports --no-headers 2>/dev/null | wc -l
  ) | awk '{sum+=$1} END {print sum+0}'
}

kubectl scale deployment trivy-operator -n trivy-system --replicas=0 >/dev/null
kubectl wait --for=delete pod -l app.kubernetes.io/name=trivy-operator -n trivy-system --timeout=120s >/dev/null 2>&1 || true

total_reports=$(count_reports)

if [[ "$total_reports" -eq 0 ]]; then
  echo "Fehler: Keine Trivy-Reports gefunden (Baseline = 0)."
  exit 1
fi

for r in "${namespaced[@]}"; do
  kubectl delete "$r" --all -A --ignore-not-found --wait=false >/dev/null 2>&1 || true
done

sleep 2

for r in "${clusterwide[@]}"; do
  kubectl delete "$r" --all --ignore-not-found --wait=false >/dev/null 2>&1 || true
done

while true; do
  remaining_reports=$(count_reports)
  if [[ "$remaining_reports" -eq 0 ]]; then
    break
  fi
  sleep 1
done

kubectl scale deployment trivy-operator -n trivy-system --replicas=1 >/dev/null
kubectl rollout status deployment/trivy-operator -n trivy-system --timeout=120s >/dev/null

START_TS=$(date +%s.%N)
START_EPOCH=$(date +%s)

while true; do
  current_reports=$(count_reports)
  elapsed=$(( $(date +%s) - START_EPOCH ))

  printf "\r[trivy] reports: %d/%d | elapsed: %ds" \
    "$current_reports" "$total_reports" "$elapsed"

  if [[ "$current_reports" -ge "$total_reports" ]]; then
    break
  fi

  if [[ "$elapsed" -ge "$TIMEOUT_SECONDS" ]]; then
    echo
    echo "Timeout nach ${TIMEOUT_SECONDS}s."
    exit 1
  fi

  sleep 1
done

END_TS=$(date +%s.%N)
DURATION=$(awk "BEGIN {printf \"%.3f\", $END_TS - $START_TS}")

echo
echo "Gesamtdauer bis alle Reports wieder erstellt: ${DURATION} Sekunden"