# POST-S-BOX Folded-8 online

## Configuration role

- Class: IS-Lock POST-S-BOX.
- H setting: Default shared-H setting: the 64 locations use the same H.
- Retained Vivado Design: `ascon128a_islock_post_full_fpga`.
- Representative FPGA/ASIC pair: True.

## Result

| Metric | Value |
|---|---:|
| LUTs | 5,329 |
| LUT overhead vs. Baseline | 279.02% |
| FFs | 1,481 |
| FF overhead vs. Baseline | 72.61% |
| Synthesis WNS at 10 ns | 6.234 ns |
| Latency | 547 cycles |
| Modeled throughput at 100 MHz | 46.80 Mb/s |
| Throughput relative to Baseline | 13.53% |

## Interpretation

Online H/H^-1 generation is included. Retained Vivado Design uses the token full, but the manuscript configuration is online.

## Retained naming notes

- Retained Vivado name contains 'full'; this corresponds to the manuscript online configuration.

## Evidence files

- [`ascon128a_islock_post_full_fpga_utilization.rpt`](reports/ascon128a_islock_post_full_fpga_utilization.rpt): top-level LUT/FF utilization evidence.
- [`ascon128a_islock_post_full_fpga_timing_summary_100MHz.rpt`](reports/ascon128a_islock_post_full_fpga_timing_summary_100MHz.rpt): synthesized timing summary and WNS evidence.

## Scope

These are Vivado OOC synthesized reports for `xc7k160tfbg484-1`. They are sufficient to verify the table row but do not constitute a routed FPGA implementation or board measurement.
