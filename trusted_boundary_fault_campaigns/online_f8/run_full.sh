#!/usr/bin/env bash
set -euo pipefail
set -o pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD="$ROOT/build/reproduced_full"
RESULT="$ROOT/results/reproduced_full"
EXE="$BUILD/online_f8_boundary_full"
rm -rf "$BUILD" "$RESULT"
mkdir -p "$BUILD" "$RESULT"

echo "[1/3] Compile full campaign: 32 table entries, 5 generator points"
iverilog -g2012 -Wall \
    -s tb_online_f8_boundary_campaign \
    -o "$EXE" \
    "$ROOT/rtl/00_islock_present_hgen_reference.sv" \
    "$ROOT/rtl/10_ascon128a_islock_post_online_f8_reference.sv" \
    "$ROOT/rtl/20_islock_present_hgen_fi_sim.sv" \
    "$ROOT/rtl/30_ascon128a_islock_post_online_f8_fi_sim.sv" \
    "$ROOT/tb/tb_online_f8_boundary_campaign.sv"

echo "[2/3] Run 105-trial complete campaign"
(
    cd "$RESULT"
    vvp "$EXE" 2>&1 | tee run.log
)
grep -q 'CLEAN_EQUIVALENCE_PASS authorized_latency=547 unauthorized_latency=547' "$RESULT/run.log"
grep -q 'Total trials           : 105' "$RESULT/run.log"
grep -q 'ONLINE F8 GENERATION/AUTHORIZATION BOUNDARY CAMPAIGN COMPLETE' "$RESULT/run.log"

echo "[3/3] Analyze complete campaign"
python3 "$ROOT/scripts/analyze_results.py" \
    "$RESULT/online_f8_boundary_results.csv" \
    "$RESULT/analysis"

echo "ONLINE_F8_BOUNDARY_FULL_OK"
echo "Raw CSV : $RESULT/online_f8_boundary_results.csv"
echo "Summary : $RESULT/analysis/SUMMARY.md"
echo "Table   : $RESULT/analysis/target_summary.csv"
