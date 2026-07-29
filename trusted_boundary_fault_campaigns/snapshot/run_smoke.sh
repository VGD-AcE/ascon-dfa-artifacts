#!/usr/bin/env bash
set -euo pipefail
set -o pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD="$ROOT/build/reproduced_smoke"
RESULT="$ROOT/results/reproduced_smoke"
EXE="$BUILD/snapshot_fi_smoke"

rm -rf "$BUILD" "$RESULT"
mkdir -p "$BUILD" "$RESULT"

echo "[1/3] Compile smoke campaign: 8 bits per target"
iverilog -g2012 -Wall \
    -DSNAPSHOT_SCAN_BITS=8 \
    -s tb_snapshot_trusted_boundary_campaign \
    -o "$EXE" \
    "$ROOT/rtl/ascon128a_snapshot_area_min_tag_fpga_opt.sv" \
    "$ROOT/rtl/ascon128a_snapshot_trusted_boundary_fi_sim.sv" \
    "$ROOT/tb/tb_snapshot_trusted_boundary_campaign.sv"

echo "[2/3] Run smoke campaign"
(
    cd "$RESULT"
    vvp "$EXE" 2>&1 | tee run.log
)

grep -q 'CLEAN_EQUIVALENCE_PASS latency=75' "$RESULT/run.log"
grep -q 'SNAPSHOT TRUSTED-BOUNDARY CAMPAIGN COMPLETE' "$RESULT/run.log"
grep -q 'Total trials          : 97' "$RESULT/run.log"

echo "[3/3] Analyze smoke campaign"
python3 "$ROOT/scripts/analyze_results.py" \
    "$RESULT/snapshot_trusted_boundary_results.csv" \
    "$RESULT/analysis"

echo
echo "SNAPSHOT_FI_SMOKE_OK"
echo "Summary: $RESULT/analysis/SUMMARY.md"
