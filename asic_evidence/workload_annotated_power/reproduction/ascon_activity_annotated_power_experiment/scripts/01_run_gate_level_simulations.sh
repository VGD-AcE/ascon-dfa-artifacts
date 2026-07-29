#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ENV_FILE="$PKG_ROOT/results/preflight/preflight.env"
MODE="${1:---full}"

if [[ ! -f "$ENV_FILE" ]]; then
  "$SCRIPT_DIR/00_preflight.sh"
fi
# shellcheck disable=SC1090
source "$ENV_FILE"

case "$MODE" in
  --smoke) NVEC_RUN=1 ;;
  --full)  NVEC_RUN="${NVEC:-8}" ;;
  *) echo "Usage: $0 [--smoke|--full]" >&2; exit 2 ;;
esac

SIM_ROOT="$PKG_ROOT/results/sim"
OUTPUT_ROOT="$PKG_ROOT/results/outputs"
VCD_ROOT="$PKG_ROOT/results/vcd"
mkdir -p "$SIM_ROOT" "$OUTPUT_ROOT" "$VCD_ROOT"

declare -A NETLISTS=(
  [baseline]="$BASELINE_NETLIST"
  [snapshot]="$SNAPSHOT_NETLIST"
  [offline_f4]="$OFFLINE_F4_NETLIST"
  [online_f8]="$ONLINE_F8_NETLIST"
)
declare -A TBS=(
  [baseline]="$PKG_ROOT/tb/tb_baseline_power.sv"
  [snapshot]="$PKG_ROOT/tb/tb_snapshot_power.sv"
  [offline_f4]="$PKG_ROOT/tb/tb_offline_f4_power.sv"
  [online_f8]="$PKG_ROOT/tb/tb_online_f8_power.sv"
)

run_total() {
  local id="$1"
  local dir="$SIM_ROOT/${id}_total"
  rm -rf "$dir"
  mkdir -p "$dir"
  echo "=== Gate-level simulation: ${id}_total, vectors=$NVEC_RUN ==="
  (
    cd "$dir"
    iverilog -g2012 -s tb_power \
      -I "$PKG_ROOT/tb" \
      -Ptb_power.NVEC="$NVEC_RUN" \
      -o sim.vvp \
      "$CELL_MODEL" "${NETLISTS[$id]}" "${TBS[$id]}" \
      > compile.log 2>&1
    vvp sim.vvp 2>&1 | tee run.log
    test -s activity.vcd
    test -s outputs.csv
    gzip -9 -f activity.vcd
  )
  cp "$dir/outputs.csv" "$OUTPUT_ROOT/${id}_total.csv"
  cp "$dir/activity.vcd.gz" "$VCD_ROOT/${id}_total.vcd.gz"
}

for id in baseline snapshot offline_f4 online_f8; do
  run_total "$id"
done

run_online_phase() {
  local phase="$1" macro="$2"
  local dir="$SIM_ROOT/online_f8_${phase}"
  rm -rf "$dir"
  mkdir -p "$dir"
  echo "=== Gate-level simulation: online_f8_${phase} ==="
  (
    cd "$dir"
    iverilog -g2012 -s tb_power \
      -I "$PKG_ROOT/tb" $macro \
      -o sim.vvp \
      "$CELL_MODEL" "$ONLINE_F8_NETLIST" \
      "$PKG_ROOT/tb/tb_online_f8_phase_power.sv" \
      > compile.log 2>&1
    vvp sim.vvp 2>&1 | tee run.log
    test -s activity.vcd
    gzip -9 -f activity.vcd
  )
  cp "$dir/activity.vcd.gz" "$VCD_ROOT/online_f8_${phase}.vcd.gz"
}

run_online_phase hgen "-DPHASE_HGEN"
run_online_phase crypto ""

python3 "$PKG_ROOT/tools/compare_outputs.py" \
  --outputs "$OUTPUT_ROOT" \
  --report "$PKG_ROOT/results/functional_crosscheck.md"

python3 - "$PKG_ROOT/results/run_metadata.json" "$NVEC_RUN" "$MODE" <<'PY'
import json, sys
from pathlib import Path
path = Path(sys.argv[1])
data = {
    "mode": sys.argv[3],
    "vectors_per_total_run": int(sys.argv[2]),
    "online_phase_vectors": 1,
    "vcd_type": "zero-delay post-route gate-level",
    "workload": "deterministic common authorized workload; vector 0 is the known reference vector"
}
path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY

echo "GATE_LEVEL_SIMULATIONS_OK"
echo "VCD directory: $VCD_ROOT"
echo "Cross-check:   $PKG_ROOT/results/functional_crosscheck.md"
