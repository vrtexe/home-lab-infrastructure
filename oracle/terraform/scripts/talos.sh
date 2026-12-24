#!/usr/bin/env bash
# Usage: ./scripts/talos.sh dashboard | services | logs kubelet | ...
cd "$(dirname "$0")/.." || exit 1

node="$(tofu output -json nodes | jq -r '.["control-plane-1"].public_ip')"

talosctl --nodes="$node" --endpoints="$node" --talosconfig .data/talos_config.yaml "${@}"
