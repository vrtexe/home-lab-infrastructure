#!/usr/bin/env bash
# Usage: ./scripts/talos.sh dashboard | services | logs kubelet | ...
cd "$(dirname "$0")/.." || exit 1

nodes="$(tofu output -json nodes)"
node="$(jq -r '.["control-plane-1"].private_ip' <<<"$nodes")"
endpoint="$(jq -r '.["control-plane-1"].public_ip' <<<"$nodes")"

talosctl --nodes="$node" --endpoints="$endpoint" --talosconfig .data/talos_config.yaml "${@}"
