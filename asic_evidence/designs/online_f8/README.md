# POST-S-BOX Online Folded-8 ASIC Evidence

| Item | Result |
|---|---:|
| Final cell area | 192,825.0 µm² |
| Area overhead vs. Baseline | 116.71% |
| Standard cells | 33,581 |
| Sequential cells | 1,488 |
| Setup WNS | 2.477 ns |
| Hold WNS | 0.277 ns |
| Final route DRC | 0 |
| Antenna net/pin violations | 0/0 |
| Eight-vector VCD annotation | 99.6455% |
| Eight-vector VCD total power | 18.70 mW |
| Captured-window energy/vector | 89.9938 nJ |

The eight-vector gate-level run observes 464–525 cycles, average 479.125; H/H^-1 generation takes 371–432 cycles, average 386.125. A 547-cycle fixed-input functional record is also included; workload latency is reported from the eight-vector run.

The tool-generated `6_finish.rpt` includes a default-activity power estimate. It provides a diagnostic default-activity estimate; cross-design runtime power uses the common eight-vector workload. See `../../workload_annotated_power/` for the common-workload analysis.

The timing results cover only SKY130HD TT, 25 °C, 1.8 V. Power remains a pre-silicon zero-delay VCD-annotated estimate and is not a silicon measurement.
