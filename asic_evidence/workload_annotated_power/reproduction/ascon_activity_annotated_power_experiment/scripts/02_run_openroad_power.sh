#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ENV_FILE="$PKG_ROOT/results/preflight/preflight.env"
[[ -f "$ENV_FILE" ]] || { echo "Run scripts/00_preflight.sh first" >&2; exit 1; }
# shellcheck disable=SC1090
source "$ENV_FILE"

VCD_ROOT="$PKG_ROOT/results/vcd"
POWER_ROOT="$PKG_ROOT/results/power"
TCL_ROOT="$PKG_ROOT/tcl/generated"
LOG_ROOT="$PKG_ROOT/results/openroad_logs"
mkdir -p "$POWER_ROOT" "$TCL_ROOT" "$LOG_ROOT"

# Convert a host path under FLOW_DIR to the path visible inside ORFS Docker.
to_container() {
  local path="$1"
  case "$path/" in
    "$FLOW_DIR"/*) printf '/work/%s' "${path#"$FLOW_DIR"/}" ;;
    *) echo "ERROR: path is outside ORFS flow mount: $path" >&2; exit 1 ;;
  esac
}

LIB_C="$(to_container "$LIBERTY")"
RCX_C="$(to_container "$RCX_RULES")"
SET_RC_C="$(to_container "$SET_RC")"

run_power() {
  local target="$1" design_id="$2" odb_host="$3" sdc_host="$4"
  local vcd_host="$VCD_ROOT/${target}.vcd.gz"
  [[ -s "$vcd_host" ]] || { echo "Missing VCD: $vcd_host" >&2; exit 1; }

  local odb_c sdc_c vcd_c power_c vectorless_c annotation_c timing_c
  odb_c="$(to_container "$odb_host")"
  sdc_c="$(to_container "$sdc_host")"
  vcd_c="$(to_container "$vcd_host")"
  power_c="$(to_container "$POWER_ROOT/${target}_annotated_power.rpt")"
  vectorless_c="$(to_container "$POWER_ROOT/${target}_vectorless_control.rpt")"
  annotation_c="$(to_container "$POWER_ROOT/${target}_activity_annotation.rpt")"
  timing_c="$(to_container "$POWER_ROOT/${target}_design_check.rpt")"

  local tcl_host="$TCL_ROOT/${target}.tcl"
  cat > "$tcl_host" <<EOT
set target "$target"
read_liberty "$LIB_C"
read_db "$odb_c"
read_sdc "$sdc_c"
source "$SET_RC_C"
extract_parasitics -ext_model_file "$RCX_C"

tee -file "$vectorless_c" { report_power -digits 9 }
read_vcd -scope tb_power/dut "$vcd_c"
tee -file "$annotation_c" { report_activity_annotation }
tee -file "$power_c" { report_power -digits 9 }
tee -file "$timing_c" {
  report_design_area
  report_wns
  report_tns
}
puts "POWER_ANALYSIS_OK target=$target"
exit
EOT

  echo "=== OpenROAD power: $target ($design_id) ==="
  (
    cd "$ORFS_ROOT"
    ./docker_shell openroad -no_splash "/work/$PACKAGE_REL/tcl/generated/${target}.tcl"
  ) 2>&1 | tee "$LOG_ROOT/${target}.log"

  [[ -s "$POWER_ROOT/${target}_annotated_power.rpt" ]] || {
    echo "Annotated power report missing for $target" >&2
    exit 1
  }
}

run_power baseline_total baseline "$BASELINE_ODB" "$BASELINE_SDC"
run_power snapshot_total snapshot "$SNAPSHOT_ODB" "$SNAPSHOT_SDC"
run_power offline_f4_total offline_f4 "$OFFLINE_F4_ODB" "$OFFLINE_F4_SDC"
run_power online_f8_total online_f8 "$ONLINE_F8_ODB" "$ONLINE_F8_SDC"
run_power online_f8_hgen online_f8 "$ONLINE_F8_ODB" "$ONLINE_F8_SDC"
run_power online_f8_crypto online_f8 "$ONLINE_F8_ODB" "$ONLINE_F8_SDC"

echo "OPENROAD_POWER_ANALYSIS_OK"
echo "Reports: $POWER_ROOT"
