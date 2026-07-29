#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
python3 "$PKG_ROOT/tools/analyze_power_results.py" --root "$PKG_ROOT"

echo "=== Summary ==="
cat "$PKG_ROOT/results/summary/SUMMARY.md"
