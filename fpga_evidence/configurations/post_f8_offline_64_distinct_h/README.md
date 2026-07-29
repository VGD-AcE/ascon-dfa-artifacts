# POST-S-BOX Folded-8 offline/precomputed (64 distinct H)

## Configuration role

- Class: IS-Lock POST-S-BOX.
- H setting: 64 different H transforms.
- Retained Vivado Design: `ascon128a_islock_post_online_fpga`.
- Representative FPGA/ASIC pair: False.

## Result

| Metric | Value |
|---|---:|
| LUTs | 9,038 |
| LUT overhead vs. Baseline | 542.82% |
| FFs | 876 |
| FF overhead vs. Baseline | 2.10% |
| Synthesis WNS at 10 ns | 6.051 ns |
| Latency | 93 cycles |
| Modeled throughput at 100 MHz | 275.27 Mb/s |
| Throughput relative to Baseline | 79.57% |

## Interpretation

Scalability experiment in which the 64 locations use different H transforms. It keeps the 93-cycle latency of the shared-H Folded-8 offline configuration but more than doubles LUT use.

## Retained naming notes

- Retained Vivado name contains 'online'; this corresponds to the manuscript offline/precomputed configuration.

## Evidence files

- [`ascon128a_islock_post_online_fpga_utilization.rpt`](reports/ascon128a_islock_post_online_fpga_utilization.rpt): top-level LUT/FF utilization evidence.
- [`ascon128a_islock_post_online_fpga_timing_summary_100MHz.rpt`](reports/ascon128a_islock_post_online_fpga_timing_summary_100MHz.rpt): synthesized timing summary and WNS evidence.

## Scope

These are Vivado OOC synthesized reports for `xc7k160tfbg484-1`. They are sufficient to verify the table row but do not constitute a routed FPGA implementation or board measurement.
