# Recommended Snapshot

## Configuration role

- Class: Snapshot.
- H setting: Not applicable.
- Retained Vivado Design: `ascon128a_snapshot_area_min_tag_fpga_opt`.
- Representative FPGA/ASIC pair: True.

## Result

| Metric | Value |
|---|---:|
| LUTs | 1,656 |
| LUT overhead vs. Baseline | 17.78% |
| FFs | 1,311 |
| FF overhead vs. Baseline | 52.80% |
| Synthesis WNS at 10 ns | 5.207 ns |
| Latency | 75 cycles |
| Modeled throughput at 100 MHz | 341.33 Mb/s |
| Throughput relative to Baseline | 98.66% |

## Interpretation

Area-minimized S10 checkpoint with forward replay of rounds 11–12 and a 128-bit Y3||Y4 comparison. It adds one cycle relative to Baseline.

## Retained naming notes

- No naming exception is required.

## Evidence files

- [`ascon128a_snapshot_area_min_tag_fpga_opt_utilization.rpt`](reports/ascon128a_snapshot_area_min_tag_fpga_opt_utilization.rpt): top-level LUT/FF utilization evidence.
- [`ascon128a_snapshot_area_min_tag_fpga_opt_timing_summary_100MHz.rpt`](reports/ascon128a_snapshot_area_min_tag_fpga_opt_timing_summary_100MHz.rpt): synthesized timing summary and WNS evidence.

## Scope

These are Vivado OOC synthesized reports for `xc7k160tfbg484-1`. They are sufficient to verify the table row but do not constitute a routed FPGA implementation or board measurement.
