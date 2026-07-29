# POST-S-BOX Offline Folded-4 ASIC Evidence

| Item | Result |
|---|---:|
| Final cell area | 133,994.0 µm² |
| Area overhead vs. Baseline | 50.59% |
| Standard cells | 22,773 |
| Sequential cells | 864 |
| Setup WNS | 2.036 ns |
| Hold WNS | 0.300 ns |
| Final route DRC | 0 |
| Antenna net/pin violations | 0/0 |
| Eight-vector VCD annotation | 99.6222% |
| Eight-vector VCD total power | 21.10 mW |
| Captured-window energy/vector | 23.2364 nJ |

The final gate-level power testbench observes 108 start-to-done cycles. The retained FPGA/reporting reference is 109 cycles; the one-cycle difference is a counting-boundary difference. External H/H^-1 generation and provisioning are excluded.

The tool-generated `6_finish.rpt` includes a default-activity power estimate. It provides a diagnostic default-activity estimate; cross-design runtime power uses the common eight-vector workload. See `../../workload_annotated_power/` for the common-workload analysis.

The timing results cover only SKY130HD TT, 25 °C, 1.8 V. Power remains a pre-silicon zero-delay VCD-annotated estimate and is not a silicon measurement.
