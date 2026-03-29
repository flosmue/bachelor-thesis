#!/usr/bin/env bash
set -euo pipefail

POLL_INTERVAL_SECONDS="${POLL_INTERVAL_SECONDS:-2}"
TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-300}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORKLOAD_DIR="$(realpath "$SCRIPT_DIR/../../../workload")"

overlays_dir="$WORKLOAD_DIR/overlays"
output_dir="$(realpath "$SCRIPT_DIR/../../../results/workload")"
job_path="$(realpath "$SCRIPT_DIR/kube-bench.yaml")"

wait_for_job_terminate() {
  local deadline=$((SECONDS + TIMEOUT_SECONDS))
  while true; do
    kubectl -n tc wait --for=condition=complete job/kube-bench-master --timeout=0s >/dev/null 2>&1 && return 0
    kubectl -n tc wait --for=condition=failed job/kube-bench-master --timeout=0s >/dev/null 2>&1 && {
      echo "ERROR: Job ist fehlgeschlagen: kube-bench-master" >&2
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
  POD=$(kubectl -n tc get pod -l job-name=kube-bench-master -o jsonpath='{.items[0].metadata.name}')
  kubectl -n tc logs "$POD" > "$out_file"
  echo "Logs exportiert: $out_file"
}

mkdir -p "$output_dir"

for dir in "$overlays_dir"/*/; do
  [[ -d "$dir" ]] || continue
  overlay_name="$(basename "${dir%/}")"

  echo "Applying overlay: $overlay_name ($dir)"
  kubectl apply -k "$dir"
  kubectl apply -f "$job_path"

  wait_for_job_terminate

  out_file="${output_dir}/${overlay_name}.log"
  export_log "${out_file}"

  kubectl delete -k "$dir" 
  kubectl delete -f "$job_path" -n tc
done