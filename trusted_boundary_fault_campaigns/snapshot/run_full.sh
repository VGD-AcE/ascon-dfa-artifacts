#!/usr/bin/env bash
set -euo pipefail
set -o pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD="$ROOT/build/reproduced_full"
RESULT="$ROOT/results/reproduced_full"
EXE="$BUILD/snapshot_fi_full"

rm -rf "$BUILD" "$RESULT"
mkdir -p "$BUILD" "$RESULT"

echo "[1/3] Compile complete campaign: 320 bits per target"
iverilog -g2012 -Wall \
    -s tb_snapshot_trusted_boundary_campaign \
    -o "$EXE" \
    "$ROOT/rtl/ascon128a_snapshot_area_min_tag_fpga_opt.sv" \
    "$ROOT/rtl/ascon128a_snapshot_trusted_boundary_fi_sim.sv" \
    "$ROOT/tb/tb_snapshot_trusted_boundary_campaign.sv"

echo "[2/3] Run 3841-trial campaign"
(
    cd "$RESULT"
    vvp "$EXE" 2>&1 | tee run.log
)

grep -q 'CLEAN_EQUIVALENCE_PASS latency=75' "$RESULT/run.log"
grep -q 'SNAPSHOT TRUSTED-BOUNDARY CAMPAIGN COMPLETE' "$RESULT/run.log"
grep -q 'Total trials          : 3841' "$RESULT/run.log"

echo "[3/3] Analyze complete campaign"
python3 "$ROOT/scripts/analyze_results.py" \
    "$RESULT/snapshot_trusted_boundary_results.csv" \
    "$RESULT/analysis"

echo
echo "SNAPSHOT_FI_FULL_OK"
echo "Raw CSV : $RESULT/snapshot_trusted_boundary_results.csv"
echo "Summary : $RESULT/analysis/SUMMARY.md"
echo "Table   : $RESULT/analysis/target_summary.csv"
