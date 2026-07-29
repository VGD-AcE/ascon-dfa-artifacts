# Recommended Snapshot ASIC Evidence

| Item | Result |
|---|---:|
| Final cell area | 111,562.0 µm² |
| Area overhead vs. Baseline | 25.38% |
| Standard cells | 17,643 |
| Sequential cells | 1,307 |
| Setup WNS | 3.032 ns |
| Hold WNS | 0.344 ns |
| Final route DRC | 0 |
| Antenna net/pin violations | 0/0 |
| Eight-vector VCD annotation | 99.7069% |
| Eight-vector VCD total power | 20.80 mW |
| Captured-window energy/vector | 16.0420 nJ |

The final eight-vector run completes in 75 cycles for every vector and returns the Baseline CT/TAG with reject deasserted.

The tool-generated `6_finish.rpt` includes a default-activity power estimate. It provides a diagnostic default-activity estimate; cross-design runtime power uses the common eight-vector workload. See `../../workload_annotated_power/` for the common-workload analysis.

The timing results cover only SKY130HD TT, 25 °C, 1.8 V. Power remains a pre-silicon zero-delay VCD-annotated estimate and is not a silicon measurement.
