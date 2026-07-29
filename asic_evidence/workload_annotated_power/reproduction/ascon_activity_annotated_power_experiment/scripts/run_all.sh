#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:---full}"
"$SCRIPT_DIR/00_preflight.sh"
"$SCRIPT_DIR/01_run_gate_level_simulations.sh" "$MODE"
"$SCRIPT_DIR/02_run_openroad_power.sh"
"$SCRIPT_DIR/03_analyze_results.sh"
echo "RUN_ALL_OK"
