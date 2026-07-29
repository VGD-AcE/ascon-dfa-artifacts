# Full-Snapshot

## Configuration role

- Class: Snapshot.
- H setting: Not applicable.
- Retained Vivado Design: `ascon128a_snapshot_replay_fpga_opt`.
- Representative FPGA/ASIC pair: False.

## Result

| Metric | Value |
|---|---:|
| LUTs | 1,898 |
| LUT overhead vs. Baseline | 34.99% |
| FFs | 1,510 |
| FF overhead vs. Baseline | 75.99% |
| Synthesis WNS at 10 ns | 5.082 ns |
| Latency | 76 cycles |
| Modeled throughput at 100 MHz | 336.84 Mb/s |
| Throughput relative to Baseline | 97.37% |

## Interpretation

Full replay variant. It retains 76-cycle latency while using more resources than the recommended Snapshot.

## Retained naming notes

- No naming exception is required.

## Evidence files

- [`ascon128a_snapshot_replay_fpga_opt_utilization.rpt`](reports/ascon128a_snapshot_replay_fpga_opt_utilization.rpt): top-level LUT/FF utilization evidence.
- [`ascon128a_snapshot_replay_fpga_opt_timing_summary_100MHz.rpt`](reports/ascon128a_snapshot_replay_fpga_opt_timing_summary_100MHz.rpt): synthesized timing summary and WNS evidence.

## Scope

These are Vivado OOC synthesized reports for `xc7k160tfbg484-1`. They are sufficient to verify the table row but do not constitute a routed FPGA implementation or board measurement.
