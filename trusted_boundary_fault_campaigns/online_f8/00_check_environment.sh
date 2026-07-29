#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for cmd in iverilog vvp python3 sha256sum; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "ERROR: missing command: $cmd"; exit 1; }
done

echo "Package root: $ROOT"
echo "Icarus:"
iverilog -V 2>&1 | head -n 8 || true
echo "Python:"
python3 --version

echo "Modules:"
grep -n '^module ' "$ROOT"/rtl/*.sv "$ROOT"/tb/tb_online_f8_boundary_campaign.sv

(
    cd "$ROOT"
    sha256sum -c SHA256SUMS.txt
)

echo "ONLINE_F8_BOUNDARY_ENVIRONMENT_OK"
