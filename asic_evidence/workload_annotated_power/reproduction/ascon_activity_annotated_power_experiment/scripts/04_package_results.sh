#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
STAMP="$(date +%Y%m%d_%H%M%S)"
OUT_DIR="$PKG_ROOT/results/release_$STAMP"
mkdir -p "$OUT_DIR"

cp -a "$PKG_ROOT/results/summary" "$OUT_DIR/"
cp -a "$PKG_ROOT/results/power" "$OUT_DIR/"
cp -a "$PKG_ROOT/results/openroad_logs" "$OUT_DIR/"
cp -a "$PKG_ROOT/results/outputs" "$OUT_DIR/"
cp -a "$PKG_ROOT/results/preflight/preflight.log" "$OUT_DIR/"
cp -a "$PKG_ROOT/results/run_metadata.json" "$OUT_DIR/"
cp -a "$PKG_ROOT/results/functional_crosscheck.md" "$OUT_DIR/"
cp -a "$PKG_ROOT/config/experiment.json" "$OUT_DIR/"
cp -a "$PKG_ROOT/README_CN.md" "$OUT_DIR/EXPERIMENT_README_CN.md"

if [[ "${INCLUDE_VCD:-0}" == "1" ]]; then
  cp -a "$PKG_ROOT/results/vcd" "$OUT_DIR/"
fi

(
  cd "$OUT_DIR"
  find . -type f ! -name SHA256SUMS.txt -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS.txt
)

ARCHIVE="$PKG_ROOT/results/ascon_activity_power_results_${STAMP}.tar.gz"
tar -czf "$ARCHIVE" -C "$(dirname "$OUT_DIR")" "$(basename "$OUT_DIR")"
sha256sum "$ARCHIVE" | tee "$ARCHIVE.sha256"

echo "RESULT_PACKAGE_OK"
echo "Archive: $ARCHIVE"
echo "Set INCLUDE_VCD=1 to include compressed VCD files in a new archive."
