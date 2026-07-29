#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ORFS_ROOT="${ORFS_ROOT:-$HOME/OpenROAD-flow-scripts}"
FLOW_DIR="$ORFS_ROOT/flow"
ASIC_EVIDENCE_ROOT="${ASIC_EVIDENCE_ROOT:-$HOME/ascon_four_design_evidence_20260726_082742}"
RESULTS="$PKG_ROOT/results"
mkdir -p "$RESULTS/preflight"
LOG="$RESULTS/preflight/preflight.log"
: > "$LOG"

log() { echo "$*" | tee -a "$LOG"; }
fail() { log "ERROR: $*"; exit 1; }
warn() { log "WARNING: $*"; }

log "ASCON activity-annotated power experiment preflight"
log "Package root       : $PKG_ROOT"
log "ORFS root          : $ORFS_ROOT"
log "ASIC evidence root : $ASIC_EVIDENCE_ROOT"

[[ -d "$ORFS_ROOT" ]] || fail "ORFS root not found"
[[ -d "$FLOW_DIR" ]] || fail "ORFS flow directory not found"
[[ -x "$ORFS_ROOT/docker_shell" ]] || fail "ORFS docker_shell not found or not executable"
[[ -d "$ASIC_EVIDENCE_ROOT/designs" ]] || fail "ASIC evidence designs directory not found"

case "$PKG_ROOT/" in
  "$FLOW_DIR"/*) ;;
  *) fail "Extract this package inside $FLOW_DIR so Docker can access VCDs and reports. Suggested path: $FLOW_DIR/ascon_activity_power_experiment_v1" ;;
esac
PACKAGE_REL="${PKG_ROOT#"$FLOW_DIR"/}"

for cmd in docker iverilog vvp python3 gzip sha256sum awk sed grep; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Required command not found: $cmd"
done

log "Host Icarus        : $(iverilog -V 2>&1 | head -n 1)"
log "Docker             : $(docker --version 2>&1)"

OPENROAD_VERSION="$(cd "$ORFS_ROOT" && ./docker_shell openroad -version 2>&1 | tail -n 1 || true)"
log "OpenROAD container : $OPENROAD_VERSION"
if [[ "$OPENROAD_VERSION" != *"26Q3-771-g7cfb2105c9"* ]]; then
  warn "OpenROAD version differs from the original implementation record (26Q3-771-g7cfb2105c9). Record the actual version in the final results."
fi

IMAGE_ID="$(docker image inspect openroad/orfs:latest --format '{{.Id}}' 2>/dev/null || true)"
log "ORFS image ID       : ${IMAGE_ID:-not found}"
if [[ -n "$IMAGE_ID" && "$IMAGE_ID" != "sha256:3bc303869d5e4caac8f72c854f2b1614c726b2961bbb372f54bc8fbc0e725e71" ]]; then
  warn "Docker image ID differs from the original implementation image."
fi

CELL_MODEL="${SKY130_SIM_MODEL:-}"
if [[ -n "$CELL_MODEL" && ! -f "$CELL_MODEL" ]]; then
  fail "SKY130_SIM_MODEL was set but file does not exist: $CELL_MODEL"
fi
if [[ -z "$CELL_MODEL" ]]; then
  candidates=(
    "$FLOW_DIR/platforms/sky130hd/verilog/sky130_fd_sc_hd.v"
    "$ORFS_ROOT/tools/OpenROAD-flow-scripts/flow/platforms/sky130hd/verilog/sky130_fd_sc_hd.v"
  )
  for candidate in "${candidates[@]}"; do
    if [[ -f "$candidate" ]] && grep -q 'module[[:space:]]\+sky130_fd_sc_hd__dfrtp_1' "$candidate"; then
      CELL_MODEL="$candidate"
      break
    fi
  done
fi
if [[ -z "$CELL_MODEL" ]]; then
  log "Searching for the SKY130 functional cell model..."
  while IFS= read -r candidate; do
    if grep -q 'module[[:space:]]\+sky130_fd_sc_hd__dfrtp_1' "$candidate" 2>/dev/null; then
      CELL_MODEL="$candidate"
      break
    fi
  done < <(find "$FLOW_DIR/platforms/sky130hd" "$ORFS_ROOT/tools" -type f -name '*.v' ! -iname '*blackbox*' 2>/dev/null | sort)
fi
[[ -n "$CELL_MODEL" && -f "$CELL_MODEL" ]] || fail "Could not locate a functional SKY130HD Verilog cell model. Set SKY130_SIM_MODEL=/absolute/path/to/model.v and rerun."
log "Cell simulation model: $CELL_MODEL"

LIBERTY="$FLOW_DIR/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
RCX_RULES="$FLOW_DIR/platforms/sky130hd/rcx_patterns.rules"
SET_RC="$FLOW_DIR/platforms/sky130hd/setRC.tcl"
[[ -f "$LIBERTY" ]] || fail "Liberty file missing: $LIBERTY"
[[ -f "$RCX_RULES" ]] || fail "RC extraction rules missing: $RCX_RULES"
[[ -f "$SET_RC" ]] || fail "setRC.tcl missing: $SET_RC"

check_design() {
  local id="$1" evidence="$2" orfs="$3"
  local netlist="$ASIC_EVIDENCE_ROOT/designs/$evidence/results/6_final.v"
  local result_dir="$FLOW_DIR/results/sky130hd/$orfs/base"
  local odb="$result_dir/6_1_fill.odb"
  local sdc="$result_dir/6_1_fill.sdc"
  [[ -f "$odb" ]] || odb="$result_dir/6_final.odb"
  [[ -f "$sdc" ]] || sdc="$result_dir/6_final.sdc"
  [[ -f "$netlist" ]] || fail "$id final netlist missing: $netlist"
  [[ -f "$odb" ]] || fail "$id routed ODB missing under: $result_dir"
  [[ -f "$sdc" ]] || fail "$id final SDC missing under: $result_dir"
  log "$id netlist: $netlist"
  log "$id ODB    : $odb"
  log "$id SDC    : $sdc"
  printf '%s_NETLIST=%q\n' "${id^^}" "$netlist" >> "$RESULTS/preflight/preflight.env"
  printf '%s_ODB=%q\n' "${id^^}" "$odb" >> "$RESULTS/preflight/preflight.env"
  printf '%s_SDC=%q\n' "${id^^}" "$sdc" >> "$RESULTS/preflight/preflight.env"
}

: > "$RESULTS/preflight/preflight.env"
printf 'PKG_ROOT=%q\n' "$PKG_ROOT" >> "$RESULTS/preflight/preflight.env"
printf 'ORFS_ROOT=%q\n' "$ORFS_ROOT" >> "$RESULTS/preflight/preflight.env"
printf 'FLOW_DIR=%q\n' "$FLOW_DIR" >> "$RESULTS/preflight/preflight.env"
printf 'ASIC_EVIDENCE_ROOT=%q\n' "$ASIC_EVIDENCE_ROOT" >> "$RESULTS/preflight/preflight.env"
printf 'PACKAGE_REL=%q\n' "$PACKAGE_REL" >> "$RESULTS/preflight/preflight.env"
printf 'CELL_MODEL=%q\n' "$CELL_MODEL" >> "$RESULTS/preflight/preflight.env"
printf 'LIBERTY=%q\n' "$LIBERTY" >> "$RESULTS/preflight/preflight.env"
printf 'RCX_RULES=%q\n' "$RCX_RULES" >> "$RESULTS/preflight/preflight.env"
printf 'SET_RC=%q\n' "$SET_RC" >> "$RESULTS/preflight/preflight.env"
printf 'OPENROAD_VERSION=%q\n' "$OPENROAD_VERSION" >> "$RESULTS/preflight/preflight.env"
printf 'IMAGE_ID=%q\n' "$IMAGE_ID" >> "$RESULTS/preflight/preflight.env"

check_design baseline baseline ascon_base
check_design snapshot snapshot ascon_snapshot
check_design offline_f4 offline_f4 ascon_islock_post_offline_f4_min
check_design online_f8 online_f8 ascon_islock_post_online_f8

log "Running a compile-only SKY130 cell-model sanity check..."
cat > "$RESULTS/preflight/cell_smoke.v" <<'EOV'
module cell_smoke(input wire a, output wire y);
  sky130_fd_sc_hd__inv_1 u0(.A(a), .Y(y));
endmodule
module tb; reg a; wire y; cell_smoke d(a,y); initial begin a=0; #1; a=1; #1; $finish; end endmodule
EOV
iverilog -g2012 -s tb -o "$RESULTS/preflight/cell_smoke.vvp" \
  "$CELL_MODEL" "$RESULTS/preflight/cell_smoke.v" \
  > "$RESULTS/preflight/cell_compile.log" 2>&1 \
  || fail "SKY130 cell-model compile failed. See $RESULTS/preflight/cell_compile.log"
vvp "$RESULTS/preflight/cell_smoke.vvp" > "$RESULTS/preflight/cell_run.log" 2>&1 \
  || fail "SKY130 cell-model smoke run failed"

log "PREFLIGHT_OK"
log "Environment file: $RESULTS/preflight/preflight.env"
