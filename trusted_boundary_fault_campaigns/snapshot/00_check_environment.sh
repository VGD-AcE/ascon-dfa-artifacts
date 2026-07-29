#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Package root: $ROOT"
echo

for cmd in iverilog vvp python3 sha256sum; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "ERROR: missing command: $cmd"
        exit 1
    fi
done

echo "Icarus Verilog:"
iverilog -V 2>&1 | head -n 8 || true
echo

echo "Python:"
python3 --version
echo

echo "Modules:"
grep -n '^module ' \
    "$ROOT/rtl/ascon128a_snapshot_area_min_tag_fpga_opt.sv" \
    "$ROOT/rtl/ascon128a_snapshot_trusted_boundary_fi_sim.sv" \
    "$ROOT/tb/tb_snapshot_trusted_boundary_campaign.sv"
echo

(
    cd "$ROOT"
    sha256sum -c SHA256SUMS.txt
)

echo
echo "SNAPSHOT_FI_ENVIRONMENT_OK"
