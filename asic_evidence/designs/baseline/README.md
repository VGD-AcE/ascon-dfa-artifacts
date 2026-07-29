# Baseline ASIC Evidence

| Item | Result |
|---|---:|
| Final cell area | 88,980.3 µm² |
| Area overhead vs. Baseline | 0.00% |
| Standard cells | 15,529 |
| Sequential cells | 856 |
| Setup WNS | 4.897 ns |
| Hold WNS | 0.281 ns |
| Final route DRC | 0 |
| Antenna net/pin violations | 0/0 |
| Eight-vector VCD annotation | 99.7496% |
| Eight-vector VCD total power | 16.50 mW |
| Captured-window energy/vector | 12.5606 nJ |

The final eight-vector run completes in 74 cycles for every vector and supplies the reference CT/TAG.

The tool-generated `6_finish.rpt` includes a default-activity power estimate. It provides a diagnostic default-activity estimate; cross-design runtime power uses the common eight-vector workload. See `../../workload_annotated_power/` for the common-workload analysis.

The timing results cover only SKY130HD TT, 25 °C, 1.8 V. Power remains a pre-silicon zero-delay VCD-annotated estimate and is not a silicon measurement.
