# POST-S-BOX Folded-2 offline/precomputed

## Configuration role

- Class: IS-Lock POST-S-BOX.
- H setting: Shared H.
- Retained Vivado Design: `ascon128a_islock_post_online_fpga_folded2`.
- Representative FPGA/ASIC pair: False.

## Result

| Metric | Value |
|---|---:|
| LUTs | 3,926 |
| LUT overhead vs. Baseline | 179.23% |
| FFs | 872 |
| FF overhead vs. Baseline | 1.63% |
| Synthesis WNS at 10 ns | 5.280 ns |
| Latency | 141 cycles |
| Modeled throughput at 100 MHz | 181.56 Mb/s |
| Throughput relative to Baseline | 52.48% |

## Interpretation

More aggressively folded offline configuration. It provides the lowest throughput among the retained offline variants.

## Retained naming notes

- Retained Vivado name contains 'online'; this corresponds to the manuscript offline/precomputed configuration.

## Evidence files

- [`ascon128a_islock_post_online_fpga_folded2_utilization.rpt`](reports/ascon128a_islock_post_online_fpga_folded2_utilization.rpt): top-level LUT/FF utilization evidence.
- [`ascon128a_islock_post_online_fpga_folded2_timing_summary_100MHz.rpt`](reports/ascon128a_islock_post_online_fpga_folded2_timing_summary_100MHz.rpt): synthesized timing summary and WNS evidence.

## Scope

These are Vivado OOC synthesized reports for `xc7k160tfbg484-1`. They are sufficient to verify the table row but do not constitute a routed FPGA implementation or board measurement.
