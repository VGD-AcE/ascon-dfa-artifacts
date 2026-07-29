# POST-S-BOX Folded-4 offline/precomputed

## Configuration role

- Class: IS-Lock POST-S-BOX.
- H setting: Shared H.
- Retained Vivado Design: `ascon128a_islock_post_online_fpga_folded4`.
- Representative FPGA/ASIC pair: True.

## Result

| Metric | Value |
|---|---:|
| LUTs | 3,828 |
| LUT overhead vs. Baseline | 172.26% |
| FFs | 864 |
| FF overhead vs. Baseline | 0.70% |
| Synthesis WNS at 10 ns | 6.047 ns |
| Latency | 109 cycles |
| Modeled throughput at 100 MHz | 234.86 Mb/s |
| Throughput relative to Baseline | 67.89% |

## Interpretation

Representative offline ASIC configuration. Folding reduces combinational resources relative to the 64-distinct-H case at the cost of additional cycles.

## Retained naming notes

- Retained Vivado name contains 'online'; this corresponds to the manuscript offline/precomputed configuration.

## Evidence files

- [`ascon128a_islock_post_online_fpga_folded4_utilization.rpt`](reports/ascon128a_islock_post_online_fpga_folded4_utilization.rpt): top-level LUT/FF utilization evidence.
- [`ascon128a_islock_post_online_fpga_folded4_timing_summary_100MHz.rpt`](reports/ascon128a_islock_post_online_fpga_folded4_timing_summary_100MHz.rpt): synthesized timing summary and WNS evidence.

## Scope

These are Vivado OOC synthesized reports for `xc7k160tfbg484-1`. They are sufficient to verify the table row but do not constitute a routed FPGA implementation or board measurement.
