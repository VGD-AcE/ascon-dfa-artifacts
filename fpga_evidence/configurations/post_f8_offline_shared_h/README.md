# POST-S-BOX Folded-8 offline/precomputed

## Configuration role

- Class: IS-Lock POST-S-BOX.
- H setting: Default shared-H setting: the 64 locations use the same H.
- Retained Vivado Design: `ascon128a_islock_post_online_fpga`.
- Representative FPGA/ASIC pair: False.

## Result

| Metric | Value |
|---|---:|
| LUTs | 4,050 |
| LUT overhead vs. Baseline | 188.05% |
| FFs | 858 |
| FF overhead vs. Baseline | 0.00% |
| Synthesis WNS at 10 ns | 6.184 ns |
| Latency | 93 cycles |
| Modeled throughput at 100 MHz | 275.27 Mb/s |
| Throughput relative to Baseline | 79.57% |

## Interpretation

H/H^-1 are precomputed/provisioned outside the measured core. Retained Vivado Design uses the token online, but the manuscript configuration is offline/precomputed.

## Retained naming notes

- Retained Vivado name contains 'online'; this corresponds to the manuscript offline/precomputed configuration.

## Evidence files

- [`ascon128a_islock_post_online_fpga_utilization.rpt`](reports/ascon128a_islock_post_online_fpga_utilization.rpt): top-level LUT/FF utilization evidence.
- [`ascon128a_islock_post_online_fpga_timing_summary_100MHz.rpt`](reports/ascon128a_islock_post_online_fpga_timing_summary_100MHz.rpt): synthesized timing summary and WNS evidence.

## Scope

These are Vivado OOC synthesized reports for `xc7k160tfbg484-1`. They are sufficient to verify the table row but do not constitute a routed FPGA implementation or board measurement.
