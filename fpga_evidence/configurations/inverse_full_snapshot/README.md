# Inverse-Full-Snapshot

## Configuration role

- Class: Snapshot.
- H setting: Not applicable.
- Retained Vivado Design: `ascon128a_snapshot_inverse_fpga_opt`.
- Representative FPGA/ASIC pair: False.

## Result

| Metric | Value |
|---|---:|
| LUTs | 3,851 |
| LUT overhead vs. Baseline | 173.90% |
| FFs | 1,832 |
| FF overhead vs. Baseline | 113.52% |
| Synthesis WNS at 10 ns | 1.997 ns |
| Latency | 76 cycles |
| Modeled throughput at 100 MHz | 336.84 Mb/s |
| Throughput relative to Baseline | 97.37% |

## Interpretation

Inverse replay variant. It has the same 76-cycle latency as Full-Snapshot but substantially higher LUT/FF cost.

## Retained naming notes

- No naming exception is required.

## Evidence files

- [`ascon128a_snapshot_inverse_fpga_opt_utilization.rpt`](reports/ascon128a_snapshot_inverse_fpga_opt_utilization.rpt): top-level LUT/FF utilization evidence.
- [`ascon128a_snapshot_inverse_fpga_opt_timing_summary_100MHz.rpt`](reports/ascon128a_snapshot_inverse_fpga_opt_timing_summary_100MHz.rpt): synthesized timing summary and WNS evidence.

## Scope

These are Vivado OOC synthesized reports for `xc7k160tfbg484-1`. They are sufficient to verify the table row but do not constitute a routed FPGA implementation or board measurement.
