#!/usr/bin/env bash
set -euo pipefail

POLL_INTERVAL_SECONDS="${POLL_INTERVAL_SECONDS:-2}"
TIMEOUT_SECONDS="${TIMEOUT_SECONDS:-300}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORKLOAD_DIR="$(realpath "$SCRIPT_DIR/../../workload")"

overlays_dir="$WORKLOAD_DIR/overlays"
base_dir="$WORKLOAD_DIR/base"
output_dir="$(realpath "$SCRIPT_DIR/../../results/workload")"

ns_args() {
  local ns="${1:-}"
  if [[ -n "${ns}" ]]; then
    printf -- "-n %s" "${ns}"
  fi
}

crs_exist() {
  local resource="$1" ns="${2:-}"
  kubectl get "${resource}" $(ns_args "${ns}") >/dev/null 2>&1
}

wait_for_crs_exist() {
  local resource="$1" ns="${2:-}"
  local deadline=$((SECONDS + TIMEOUT_SECONDS))
  until crs_exist "${resource}" "${ns}"; do
    if (( SECONDS >= deadline )); then
      echo "ERROR: Timeout: CR ${resource} wurde nicht erstellt innerhalb ${TIMEOUT_SECONDS}s" >&2
      return 1
    fi
    sleep "${POLL_INTERVAL_SECONDS}"
  done
}

delete_crs() {
  local resource="$1" ns="${2:-}"
  wait_for_crs_exist "${resource}" "${ns}"
  kubectl delete "${resource}" $(ns_args "${ns}") --all  >/dev/null 2>&1
  sleep "${POLL_INTERVAL_SECONDS}"
}

export_cr_yaml() {
  local resource="$1" ns="${2:-}" out_file="$3"
  mkdir -p "$(dirname "${out_file}")"
  kubectl get "${resource}" $(ns_args "${ns}") -o yaml > "${out_file}"
  echo "Success!"
}

read_metadata() {
  local file="$1"

  if [[ ! -f "${file}" ]]; then
    echo "ERROR: metadata.yaml nicht gefunden: ${file}" >&2
    return 1
  fi  

  local has_crs
  has_crs="$(yq e 'has("crs")' "${file}")"
  if [[ "${has_crs}" == "true" ]]; then
    yq e -o=tsv '.crs[] | [.ressource, (.namespace // "")] | @tsv' "${file}" \
      | awk -F'\t' '{print $1"|" $2}'
    return 0
  fi

  local has_cr
  has_cr="$(yq e 'has("cr")' "${file}")"
  if [[ "${has_cr}" == "true" ]]; then
    yq e -o=tsv '.cr[] | [.ressource, (.namespace // "")] | @tsv' "${file}" \
      | awk -F'\t' '{print $1"|" $2}'
    return 0
  fi

  echo "ERROR: metadata.yaml muss 'cr:' oder 'crs:' enthalten: ${file}" >&2
  return 1
}

mkdir -p "$output_dir"

for dir in "$overlays_dir"/*/; do
  [[ -d "$dir" ]] || continue
  overlay_name="$(basename "${dir%/}")"
  metadata_file="${dir%/}/metadata.yaml"

  echo "Applying overlay: $overlay_name ($dir)"
  kubectl apply -k "$dir"

  while IFS='|' read -r resource namespace; do
    if [[ -z "$resource" ]]; then
      echo "ERROR: resource ist leer in $metadata_file" >&2
      exit 1
    fi

    delete_crs "${resource}" "${namespace}"

    wait_for_crs_exist "${resource}" "${namespace}"

    out_file="${output_dir}/${overlay_name}/${resource}.yaml"

    export_cr_yaml "${resource}" "${namespace}" "${out_file}"

  done < <(read_metadata "${metadata_file}")

  kubectl delete -k "$dir" 
done