# Baseline

## Configuration role

- Class: Snapshot/reference.
- H setting: Not applicable.
- Retained Vivado Design: `ascon128a_base_fpga`.
- Representative FPGA/ASIC pair: True.

## Result

| Metric | Value |
|---|---:|
| LUTs | 1,406 |
| LUT overhead vs. Baseline | 0.00% |
| FFs | 858 |
| FF overhead vs. Baseline | 0.00% |
| Synthesis WNS at 10 ns | 7.308 ns |
| Latency | 74 cycles |
| Modeled throughput at 100 MHz | 345.95 Mb/s |
| Throughput relative to Baseline | 100.00% |

## Interpretation

Reference implementation used to compute FPGA resource and throughput overheads.

## Retained naming notes

- No naming exception is required.

## Evidence files

- [`ascon128a_base_fpga_utilization.rpt`](reports/ascon128a_base_fpga_utilization.rpt): top-level LUT/FF utilization evidence.
- [`ascon128a_base_fpga_timing_summary_100MHz.rpt`](reports/ascon128a_base_fpga_timing_summary_100MHz.rpt): synthesized timing summary and WNS evidence.

## Scope

These are Vivado OOC synthesized reports for `xc7k160tfbg484-1`. They are sufficient to verify the table row but do not constitute a routed FPGA implementation or board measurement.
