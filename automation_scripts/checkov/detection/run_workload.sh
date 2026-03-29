#!/usr/bin/env bash
set -euo pipefail

POLL_INTERVAL_SECONDS="${POLL_INTERVAL_SECONDS:-2}"
TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-400}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(realpath "$SCRIPT_DIR/../../..")"

WORKLOAD_DIR="$REPO_ROOT/workload"
overlays_dir="$WORKLOAD_DIR/overlays"
output_dir="$REPO_ROOT/results/workload"
job_path="$SCRIPT_DIR/checkov.yaml"

wait_for_job_terminate() {
  local deadline=$((SECONDS + TIMEOUT_SECONDS))
  while true; do
    kubectl -n checkov wait --for=condition=complete job/checkov --timeout=0s >/dev/null 2>&1 && return 0
    kubectl -n checkov wait --for=condition=failed   job/checkov --timeout=0s >/dev/null 2>&1 && {
      echo "ERROR: Job ist fehlgeschlagen: checkov" >&2
      return 1
    }
    if (( SECONDS >= deadline )); then
      echo "ERROR: Timeout: Job hat nicht terminiert innerhalb ${TIMEOUT_SECONDS}s" >&2
      return 1
    fi
    sleep "$POLL_INTERVAL_SECONDS"
  done
}

export_log() {
  local out_file="$1"
  mkdir -p "$(dirname "$out_file")"
  kubectl logs job/checkov -n checkov > "$out_file"
  echo "Logs exportiert: $out_file"
}

kubectl apply -f "$SCRIPT_DIR/namespace.yaml"
kubectl apply -f "$SCRIPT_DIR/service_account.yaml"
kubectl apply -f "$SCRIPT_DIR/cluster_role.yaml"
kubectl apply -f "$SCRIPT_DIR/cluster_role_binding.yaml"

mkdir -p "$output_dir"

for dir in "$overlays_dir"/*/; do
  [[ -d "$dir" ]] || continue
  overlay_name="$(basename "${dir%/}")"

  echo "Applying overlay: $overlay_name ($dir)"
  kubectl apply -k "$dir"
  kubectl apply -f "$job_path" -n checkov

  wait_for_job_terminate

  out_file="${output_dir}/${overlay_name}.log"
  export_log "$out_file"

  kubectl delete -k "$dir"
  kubectl delete -f "$job_path" -n checkov
done